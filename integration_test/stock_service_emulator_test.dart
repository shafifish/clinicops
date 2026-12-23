import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:clinicops/firebase_options.dart';
import 'package:clinicops/models/stock_models.dart';
import 'package:clinicops/services/stock_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'StockService shares a draft across two authenticated staff',
    (tester) async {
      final firstApp = await Firebase.initializeApp(
        options: DefaultFirebaseOptions.android,
      );

      final secondApp = await Firebase.initializeApp(
        name: 'clinicopsStaffTwoIntegrationTest',
        options: DefaultFirebaseOptions.android,
      );

      final firstAuth = FirebaseAuth.instanceFor(app: firstApp);
      final secondAuth = FirebaseAuth.instanceFor(app: secondApp);

      firstAuth.useAuthEmulator('10.0.2.2', 9099);
      secondAuth.useAuthEmulator('10.0.2.2', 9099);

      final firstDb = FirebaseFirestore.instanceFor(app: firstApp);
      final secondDb = FirebaseFirestore.instanceFor(app: secondApp);

      firstDb.useFirestoreEmulator('10.0.2.2', 8080);
      secondDb.useFirestoreEmulator('10.0.2.2', 8080);

      try {
        final firstCredential =
            await firstAuth.signInWithEmailAndPassword(
          email: 'clinicops-staff1@example.test',
          password: 'ClinicOpsTest_123!',
        );

        final secondCredential =
            await secondAuth.signInWithEmailAndPassword(
          email: 'clinicops-staff2@example.test',
          password: 'ClinicOpsTest_123!',
        );

        final firstUid = firstCredential.user!.uid;
        final secondUid = secondCredential.user!.uid;

        expect(firstUid, isNot(secondUid));

        final firstService = StockService(firestore: firstDb);
        final secondService = StockService(firestore: secondDb);

        final draftsBefore = await firstDb
            .collection('stockCountSessions')
            .where('status', isEqualTo: 'draft')
            .get();

        expect(draftsBefore.docs, isEmpty);

        // Staff 1 creates the shared draft.
        final firstDraftId =
            await firstService.getOrCreateDraft(firstUid);

        // Staff 2 retrieves the same shared draft.
        final secondDraftId =
            await secondService.getOrCreateDraft(secondUid);

        expect(firstDraftId, secondDraftId);

        final sessionId = firstDraftId;

        final draftsAfter = await firstDb
            .collection('stockCountSessions')
            .where('status', isEqualTo: 'draft')
            .get();

        expect(draftsAfter.docs, hasLength(1));

        final session = await firstDb
            .collection('stockCountSessions')
            .doc(sessionId)
            .get();

        expect(session.data()?['status'], 'draft');
        expect(session.data()?['countRevision'], 0);

        // Staff 1 saves a count.
        const item = ExpectedItem(
          'paracetamol_500mg',
          'Paracetamol 500mg',
          100,
        );

        await firstService.saveCount(
          sessionId,
          item,
          90,
          firstUid,
        );

        final savedCount = await firstDb
            .collection('stockCountSessions')
            .doc(sessionId)
            .collection('counts')
            .doc(item.id)
            .get();

        expect(savedCount.data()?['countedQuantity'], 90);
        expect(savedCount.data()?['difference'], -10);
        expect(savedCount.data()?['status'], 'shortage');

        final updatedSession = await firstDb
            .collection('stockCountSessions')
            .doc(sessionId)
            .get();

        expect(updatedSession.data()?['countRevision'], 1);

        // Staff 2 finishes the same shared session.
        final result = await secondService.finishSession(sessionId);

        expect(result.items, 1);
        expect(result.discrepancies, 1);

        // Saving or finishing again must fail.
        await expectLater(
          firstService.saveCount(
            sessionId,
            item,
            95,
            firstUid,
          ),
          throwsA(isA<StateError>()),
        );

        await expectLater(
          secondService.finishSession(sessionId),
          throwsA(isA<StateError>()),
        );

        // Staff 1 creates the next shared draft.
        final nextFirstDraftId =
            await firstService.getOrCreateDraft(firstUid);

        // Staff 2 retrieves that same new draft.
        final nextSecondDraftId =
            await secondService.getOrCreateDraft(secondUid);

        expect(nextFirstDraftId, nextSecondDraftId);
        expect(nextFirstDraftId, isNot(sessionId));

        final openDrafts = await firstDb
            .collection('stockCountSessions')
            .where('status', isEqualTo: 'draft')
            .get();

        expect(openDrafts.docs, hasLength(1));
      } finally {
        await firstAuth.signOut();
        await secondAuth.signOut();
        await secondApp.delete();
      }
    },
  );
}