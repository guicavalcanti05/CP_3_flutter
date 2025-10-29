// lib/firebase_options.dart
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      // Configuração para Web
      return const FirebaseOptions(
        apiKey: "AIzaSyDoWi_eioihWIp20UYCepwWIEUOF35dvlM",
        authDomain: "webservice-7778c.firebaseapp.com",
        projectId: "webservice-7778c",
        storageBucket: "webservice-7778c.firebasestorage.app",
        messagingSenderId: "72086098739",
        appId: "1:72086098739:web:5ae06ccf4e3858887b2446",
        measurementId: "G-FYS654CS1B",
      );
    } else {
      // Configuração para Android/iOS/Windows/Mac/Linux
      return const FirebaseOptions(
        apiKey: "AIzaSyDoWi_eioihWIp20UYCepwWIEUOF35dvlM",
        appId: "1:72086098739:web:5ae06ccf4e3858887b2446",
        messagingSenderId: "72086098739",
        projectId: "webservice-7778c",
        storageBucket: "webservice-7778c.firebasestorage.app",
      );
    }
  }
}
