import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

const introPages = [
  TvcOnboardingPage(
    icon: Icons.mail_outline,
    title: 'A digital shagun envelope',
    body: 'List what you are saving for, like a honeymoon or a first home, and let guests give shagun toward it.',
  ),
  TvcOnboardingPage(
    icon: Icons.qr_code_2,
    title: 'Share one link or QR code',
    body: 'Guests pick a goal and pay with their own UPI app, straight to you. You keep one register of every envelope.',
  ),
  TvcOnboardingPage(
    icon: Icons.lock_outline,
    title: 'Your money stays yours',
    body: 'The app never touches the money, and guests see progress, never who gave what. Sign in with Google next.',
  ),
];
