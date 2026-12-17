import 'dart:async';

import 'package:aral_project/SharedComponents/formatters.dart';
import 'package:firebase_core/firebase_core.dart';

// =====================================================================
// ARAL Inventory – ALL the alert texts in ONE place (Arabic).
//
// Why one file?
//   • To fix a word, you edit it HERE, once (before, the same sentence was
//     typed in 2-3 different screens, e.g. "No internet, and no data…").
//   • The screens only say WHAT happened (`Msg.stockTooLow(…)`), and this
//     file decides HOW it is said.
//   • Adding another language later = one more file like this one.
//
// How the texts are written (the rules we follow):
//   1. A short title, then ONE sentence with the numbers, then what to do.
//   2. No technical words ("server", "exception"), no negative numbers.
//   3. Simple standard Arabic.
//
// `Msg._()` = a private constructor, so nobody can create an object of this
// class: it is only a place for constants and functions (all `static`).
// =====================================================================
class Msg {
  const Msg._();

  // ───────────────────────── general ─────────────────────────

  /// "تعذّر حفظ العملية. حاول مرة أخرى."
  /// ONE function for the try/catch that was repeated in many screens:
  ///   [what] = the action, e.g. 'حفظ التعديل'
  ///   [error] = what was thrown. A timeout / no connection gets the
  ///   "check your internet" sentence; anything else gets "try again".
  static String failed(String what, Object error) => _isConnectionProblem(error)
      ? 'تعذّر $what. تأكد من اتصالك بالإنترنت.'
      : 'تعذّر $what. حاول مرة أخرى.';

  /// true when the error is about the connection (not about our data).
  static bool _isConnectionProblem(Object error) {
    if (error is TimeoutException) return true;
    // Firebase reports a lost connection with these codes.
    if (error is FirebaseException) {
      return error.code == 'network-error' ||
          error.code == 'unavailable' ||
          error.code == 'network-request-failed';
    }
    return false;
  }

  static const String noInternetNoData =
      'لا يوجد إنترنت ولا توجد بيانات محفوظة على هذا الهاتف. '
      'اتصل بالإنترنت مرة واحدة لتحميلها.';

  static const String somethingWrong = 'حدث خطأ. حاول مرة أخرى.';

  // ───────────────────────── scanning ─────────────────────────

  static const String scanAgain = 'مسح مرة أخرى';
  static const String enterManually = 'إدخال يدوي';

  static const String productNotFoundTitle = 'الصنف غير موجود';
  static const String locationNotFoundTitle = 'الموقع غير موجود';
  static const String checkCodeTitle = 'تحقق من الرمز';

  static const String notOurProductLabel =
      'هذا ليس ملصق صنف من ARAL. امسح ملصق ITM الموجود على الصنف.';

  /// A SHELF label was scanned on the product step.
  static String locationLabelOnProductStep(String code) =>
      '$code هو ملصق موقع. امسح ملصق الصنف أولاً.';

  /// A PRODUCT label was scanned on the shelf step.
  static String productLabelOnLocationStep(String code) =>
      '$code هو ملصق صنف. امسح ملصق الرف.';

  static String notALocationCode(String code) =>
      '$code ليس رمز موقع. امسح ملصق الرف.';

  /// Typed text that is neither an item number nor an item code.
  static String invalidItemCode(String code) =>
      '"$code" ليس رقم صنف ولا رمز صنف. '
      'اكتب الرقم الموجود تحت ملصق QR (مثل ITM-1201) '
      'أو رمز الصنف (مثل 2MFMF-BT128).';

  /// OFFLINE: only the copy saved on the phone was searched. The item may
  /// be new, so we do NOT say "not registered".
  static String notInPhoneData(String code, DateTime? savedAt) =>
      '$code غير موجود في البيانات المحفوظة على هذا الهاتف '
      '(آخر تحديث: ${savedAtText(savedAt)}). '
      'اتصل بالإنترنت للتحقق مرة أخرى.';

  static String itemIdNotRegistered(String code) =>
      'الصنف $code غير مسجّل في النظام. تأكد من الملصق أو أخبر المسؤول.';

  static String itemCodeNotRegistered(String code) =>
      'الرمز $code غير مسجّل في النظام. تأكد من الملصق أو أخبر المسؤول.';

  static String shelfCodeNotRegistered(String code) =>
      'الرمز $code غير مسجّل في النظام. '
      'تأكد من ملصق الرف أو اطلب من المسؤول إضافته.';

  /// "today, 6:58 PM" in Arabic: «اليوم 18:58» / «أمس 18:05» / «27/11 09:30».
  static String savedAtText(DateTime? t) {
    if (t == null) return 'لم تُحمَّل بعد';
    final now = DateTime.now();
    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    final time = fmtTime(t);
    if (sameDay(t, now)) return 'اليوم $time';
    if (sameDay(t, now.subtract(const Duration(days: 1)))) return 'أمس $time';
    return '${t.day}/${t.month} $time';
  }

  // ───────────────────────── worker: saving ─────────────────────────

  static const String missingProductOrLocation =
      'الصنف أو الموقع غير محدد. امسح من جديد.';

  static const String couldNotSaveTransaction =
      'تعذّر حفظ العملية. حاول مرة أخرى.';

  static const String savedOnPhone = 'تم الحفظ على هذا الهاتف';
  static const String transactionSaved = 'تم حفظ العملية';
  static const String scanNext = 'مسح التالي';
  static const String viewPending = 'عرض العمليات المنتظرة';

  static const String rowItem = 'الصنف';
  static const String rowLocation = 'الموقع';
  static const String rowSync = 'المزامنة';
  static const String rowStock = 'الرصيد';

  static String waiting(int n) => '$n بالانتظار';
  static const String pcs = 'قطعة';

  // ───────────────────────── not enough stock ─────────────────────────

  static const String notEnoughTitle = 'الكمية غير كافية';
  static const String editQuantity = 'تعديل الكمية';
  static const String cancel = 'إلغاء';

  /// Worker: taking out more than what is on the shelf.
  /// If the numbers are unknown we give a general sentence.
  static String notEnoughAtLocation({
    required String location,
    int? available,
    int? requested,
  }) => (available != null && requested != null)
      ? 'المتوفر في $location هو $available قطعة فقط، '
            'وأنت تحاول إخراج $requested قطعة.'
      : 'الكمية المطلوبة أكبر من المتوفر في المخزن.';

  /// Admin: an edit / a reverse that would take MORE than the current stock.
  ///   [title] = «لا يمكن حفظ التعديل» or «لا يمكن عكس العملية»
  ///   [take]  = how many pieces the change takes out of the stock
  /// We show the pieces that would be taken, NOT a negative balance
  /// (a "-65" is hard to understand).
  static String stockTooLow({
    required String title,
    required String itemCode,
    required int available,
    required int take,
    required String what, // 'التعديل' or 'عكس هذه العملية'
  }) =>
      '$title\n'
      'الرصيد الحالي للصنف $itemCode هو $available قطعة فقط، '
      'و$what سيخصم منه $take قطعة.';

  static const String cantSaveEdit = 'لا يمكن حفظ التعديل';
  static const String cantReverse = 'لا يمكن عكس العملية';

  static const String notEnoughToReverse = 'الرصيد لا يكفي لعكس هذه العملية.';

  /// Used when the numbers are unknown: only the title + a general reason.
  static String stockTooLowShort(String title) =>
      '$title\nالرصيد الحالي لا يكفي.';

  // ───────────────────────── admin: transaction page ─────────────────────────

  static const String changesSaved = 'تم حفظ التعديلات';
  static String reversed(String id) => 'تم عكس العملية #$id';
  static const String saveOrCancelFirst =
      'احفظ التعديلات أو ألغِها قبل عكس العملية.';
  static const String whatSaveEdit = 'حفظ التعديل';
  static const String whatReverse = 'عكس العملية';
  static const String whatCreateFile = 'إنشاء الملف';

  // ───────────────────────── pending sync (worker) ─────────────────────────

  /// The reason shown under a transaction that could not be sent.
  static String syncNotEnoughStock({int? available, int? requested}) =>
      (available != null && requested != null)
      ? 'لم تُنفَّذ العملية: المتوفر $available قطعة فقط والمطلوب $requested.'
      : 'لم تُنفَّذ العملية: الكمية المطلوبة أكبر من المتوفر.';

  static const String syncTimeout =
      'انتهى وقت الاتصال. تأكد من الإنترنت وحاول مرة أخرى.';
  static const String syncMissingItem =
      'بيانات الصنف غير موجودة. امسح الصنف من جديد.';
  static const String syncCannotReach =
      'تعذّر الاتصال. تأكد من الإنترنت وحاول مرة أخرى.';
}

/// The text direction a message needs: Arabic → right-to-left.
/// (A message that has at least one Arabic letter is treated as Arabic.)
bool isArabicText(String text) => RegExp(r'[\u0600-\u06FF]').hasMatch(text);