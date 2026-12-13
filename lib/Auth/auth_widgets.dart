// The pieces of the Log in / Sign up pages (design "A").
//
// Fix 4.6: this file was 1,400+ lines. Each group of widgets now has its
// own file in widgets/, with its own imports. This file just re-exports
// them all, so auth_page.dart still needs only ONE import:
//   import 'package:aral_project/Auth/auth_widgets.dart';
export 'components/auth_banner.dart';
export 'components/auth_buttons.dart';
export 'components/auth_common.dart';
export 'components/auth_forgot_password.dart';
export 'components/auth_form.dart';
export 'components/auth_header.dart';
export 'components/auth_request_sent.dart';
