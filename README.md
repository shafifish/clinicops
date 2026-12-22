# ClinicOps

ClinicOps is a Flutter application for clinic stock counting, reports, tasks, and AI-assisted handovers. This project is developed for TMA3084 at UNIMAS.

## Firebase setup

ClinicOps uses Firebase Authentication for sign-in and Cloud Firestore for application data.

Before testing authentication, make sure the app is connected to the intended Firebase project, the Email/Password sign-in provider is enabled, Cloud Firestore is initialized, and the project's Firestore security rules have been deployed.

## Staff account provisioning (FR14)

ClinicOps does not provide public or self-service account registration. A clinic owner or product owner creates each staff account manually in the Firebase Console. Every Authentication account must also have a matching Firestore user profile before the staff member can sign in successfully.

### 1. Create the Firebase Authentication account

1. Open the Firebase Console and select the Firebase project used by ClinicOps.
2. Open **Authentication** and go to the **Users** tab.
3. Select **Add user**.
4. Enter the staff member's email address and an initial password, then create the account.
5. Open the newly created account and copy its **User UID**. Use this exact UID in the next step.

Creating the Authentication account does not automatically create the Firestore profile required by ClinicOps.

### 2. Create the matching Firestore profile

1. In the same Firebase project, open **Firestore Database** and select the **Data** tab.
2. Create or open a collection named `users` (lowercase).
3. Add a document whose document ID is exactly the User UID copied from Firebase Authentication. Do not use an automatically generated document ID.
4. Add this field:

   | Field | Type | Value |
   |---|---|---|
   | `accountStatus` | string | `active` |

5. Save the document.

The required profile path and minimum data are:

```text
users/{firebase-auth-uid}
  accountStatus: "active"
```

The document ID must match the Authentication UID exactly. The `accountStatus` field must be a string with the exact value `active` (lowercase).

### 3. Verify the account

1. Open ClinicOps and sign in using the email address and password created in Firebase Authentication.
2. Confirm that the staff member reaches the authenticated part of the app.
3. If sign-in fails, verify that the Authentication account exists and that `users/{uid}` exists in Firestore with `accountStatus` set to `active`.

The current `AuthService.signIn()` implementation checks the profile after Firebase Authentication succeeds. If the Firestore profile is missing or the status is not `active`, the app signs the user out and rejects the sign-in.

### Deactivate a staff account

To prevent a staff account from accessing ClinicOps without deleting its data, change the corresponding Firestore profile field from `active` to a value such as `inactive`:

```text
users/{firebase-auth-uid}
  accountStatus: "inactive"
```

The app only accepts the exact status `active`. A non-active profile is rejected at sign-in, and the Firestore security rules also prevent inactive users from accessing protected application data.

If the account should be permanently removed, an authorized project administrator can also delete the Authentication account through the Firebase Console. Consider any record-retention requirements before deleting associated Firestore data.

## Authentication and security notes

- Only the clinic owner or product owner should provision staff accounts.
- Do not add a public registration flow or let the mobile app create documents in the `users` collection.
- The Firestore rules intentionally allow a signed-in user to read only their own `users/{uid}` document and deny client-side writes to the entire `users` collection.
- Keep these restrictions. Do not change `allow write: if false` to permit client-side profile creation.
- Never put staff passwords, service-account credentials, or other private credentials in this repository or in screenshots shared publicly.

## Relevant Firebase documentation

- [Manage users in Firebase Authentication](https://firebase.google.com/docs/auth/flutter/manage-users)
- [Manage Cloud Firestore with the Firebase Console](https://firebase.google.com/docs/firestore/using-console)
