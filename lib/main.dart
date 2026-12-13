import 'package:aral_project/app.dart';
import 'package:aral_project/app_providers.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:aral_project/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await ConnectivityService.instance.initialize();

  runApp(const AppProviders(child: MyApp()));
}
