import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/app_user.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  Stream<User?> get userStream => _auth.authStateChanges();

  Future<bool> isAdmin(String uid) async {
    final doc = await _firestore.collection('admins').doc(uid).get();
    return doc.exists;
  }

  Future<AppUser?> getCurrentUserData() async {
    User? currentUser = _auth.currentUser;
    if (currentUser != null) {
      try {
        // Add a timeout to prevent hanging on network issues
        // 1. Check in admins collection
        DocumentSnapshot adminDoc = await _firestore
            .collection('admins')
            .doc(currentUser.uid)
            .get()
            .timeout(const Duration(seconds: 10));
        
        if (adminDoc.exists) {
          final data = adminDoc.data() as Map<String, dynamic>;
          return AppUser(
            uid: currentUser.uid,
            name: data['name'] ?? "Admin",
            email: currentUser.email!,
            role: data['role'] ?? "admin",
            photoUrl: data['photoUrl'],
          );
        }

        // 2. Check in users collection
        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(currentUser.uid)
            .get()
            .timeout(const Duration(seconds: 10));
            
        if (userDoc.exists) {
          final data = userDoc.data() as Map<String, dynamic>;
          if (data['isBlocked'] == true) {
            await _auth.signOut();
            return null;
          }
          return AppUser.fromMap(data);
        }
      } catch (e) {
        debugPrint("Error fetching user data: $e");
        return null; // Return null to trigger redirect to login if not found
      }
    }
    return null;
  }

  Future<String?> signUpWithEmail(String email, String password, String name) async {
    try {
      // Check if this email is already in the admins collection (optional safeguard)
      // But usually, users just register here.
      
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      AppUser appUser = AppUser(
        uid: credential.user!.uid,
        name: name,
        email: email,
        role: 'user', 
      );

      await _firestore.collection('users').doc(appUser.uid).set(appUser.toMap());
      return null; // Success
    } on FirebaseAuthException catch (e) {
      return e.message;
    } catch (e) {
      return "Error: $e";
    }
  }

  Future<String?> signInWithEmail(String email, String password) async {
    try {
      final query = await _firestore.collection('users').where('email', isEqualTo: email).where('isBlocked', isEqualTo: true).get();
      if (query.docs.isNotEmpty) return "This account has been blocked by admin.";
      
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message;
    } catch (e) {
      return "Error: $e";
    }
  }

  Future<String?> signInWithGoogle() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return "Google sign-in cancelled.";
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      UserCredential userCredential = await _auth.signInWithCredential(credential);
      final uid = userCredential.user!.uid;

      // Check if user exists in admins or users
      DocumentReference adminRef = _firestore.collection('admins').doc(uid);
      DocumentSnapshot adminDoc = await adminRef.get();
      
      Map<String, dynamic> userData = {
        'uid': uid,
        'name': userCredential.user!.displayName ?? 'New User',
        'email': userCredential.user!.email ?? '',
        'photoUrl': userCredential.user!.photoURL,
        'lastLogin': FieldValue.serverTimestamp(),
      };

      if (adminDoc.exists) {
        // Update admin info but keep role
        await adminRef.update(userData);
      } else {
        DocumentReference userRef = _firestore.collection('users').doc(uid);
        DocumentSnapshot userDoc = await userRef.get();
        if (!userDoc.exists) {
          userData['role'] = 'user';
          await userRef.set(userData);
        } else {
          await userRef.update(userData);
        }
      }
      return null;
    } on FirebaseAuthException catch (e) {
      debugPrint("FirebaseAuthException during Google sign-in: ${e.code} - ${e.message}");
      return e.message;
    } catch (e, stack) {
      debugPrint("Unexpected error during Google sign-in: $e");
      debugPrint(stack.toString());
      return "An unexpected error occurred: $e";
    }
  }

  Future<void> seedRequestedUsers() async {
    final List<Map<String, dynamic>> adminsToSeed = [
      {'email': 'admin@gmail.com', 'password': 'Admin123456#@', 'name': 'Admin', 'role': 'admin'},
      {'email': 'co-admin1@gmail.com', 'password': 'Admin123456@', 'name': 'Co-Admin 1', 'role': 'co-admin'},
      {'email': 'co-admin2@gmail.com', 'password': 'Admin@123456', 'name': 'Co-Admin 2', 'role': 'co-admin'},
    ];

    final List<Map<String, dynamic>> usersToSeed = [
      {'email': 'waiz@gmail.com', 'password': '123456789', 'name': 'waiz', 'role': 'user'},
      {'email': 'waiz1@gmail.com', 'password': '12345678', 'name': 'waiz1', 'role': 'user'},
      {'email': 'waiz2@gmail.com', 'password': '1234567', 'name': 'waiz2', 'role': 'user'},
    ];

    for (var admin in adminsToSeed) {
      try {
        UserCredential cred = await _auth.createUserWithEmailAndPassword(
          email: admin['email'],
          password: admin['password'],
        );
        await _firestore.collection('admins').doc(cred.user!.uid).set({
          'name': admin['name'],
          'email': admin['email'],
          'role': admin['role'],
          'created_at': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint("Admin user ${admin['email']} already exists or error: $e");
        // Fallback: If exists, update Firestore
        try {
           final signIn = await _auth.signInWithEmailAndPassword(email: admin['email'], password: admin['password']);
           await _firestore.collection('admins').doc(signIn.user!.uid).set({
             'name': admin['name'],
             'email': admin['email'],
             'role': admin['role'],
             'created_at': FieldValue.serverTimestamp(),
           });
        } catch (inner) {
           debugPrint("Fatal seeding error: $inner");
        }
      }
    }

    for (var user in usersToSeed) {
      try {
        UserCredential cred = await _auth.createUserWithEmailAndPassword(
          email: user['email'],
          password: user['password'],
        );
        await _firestore.collection('users').doc(cred.user!.uid).set({
          'name': user['name'],
          'email': user['email'],
          'role': user['role'],
          'created_at': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint("Standard user ${user['email']} already exists or error: $e");
        try {
           final signIn = await _auth.signInWithEmailAndPassword(email: user['email'], password: user['password']);
           await _firestore.collection('users').doc(signIn.user!.uid).set({
             'name': user['name'],
             'email': user['email'],
             'role': user['role'],
             'created_at': FieldValue.serverTimestamp(),
           });
        } catch (inner) {
           debugPrint("Fatal seeding error: $inner");
        }
      }
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }
}
