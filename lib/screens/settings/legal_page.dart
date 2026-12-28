import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/l10n/l10n.dart';
import 'package:bagan_pilgrimage/theme/brand.dart';

/// In-app Terms / Privacy Policy text pages (my/en). Plain-language
/// summary of how this app actually works; not a substitute for
/// formal legal documents if the app is published commercially.
class LegalPage extends StatelessWidget {
  const LegalPage({super.key, required this.privacy});

  final bool privacy;

  @override
  Widget build(BuildContext context) {
    final my = AppSettingsLocale.isMy(context);
    final sections = privacy ? _privacy(my) : _terms(my);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          privacy ? context.l10n.privacyPolicyTitle : context.l10n.termsTitle,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          for (final section in sections) ...[
            Text(
              section.$1,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Brand.terracotta,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(section.$2, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 18),
          ],
        ],
      ),
    );
  }

  List<(String, String)> _terms(bool my) => my
      ? const [
          (
            'အသုံးပြုမှု',
            'ဤ app ကို ခရီးစဉ် မှတ်တမ်းတင်ရန်၊ နေရာများ မျှဝေရန်နှင့် သူငယ်ချင်းများနှင့် ဆက်သွယ်ရန် အသုံးပြုနိုင်ပါသည်။ သင် တင်သော ပို့စ်၊ ပုံနှင့် မှတ်ချက်များအတွက် သင်ကိုယ်တိုင် တာဝန်ရှိပါသည်။',
          ),
          (
            'မပြုလုပ်ရမည့်အရာများ',
            'တခြားသူကို ထိခိုက်စေသော၊ လိမ်လည်သော၊ သို့မဟုတ် ဥပဒေနှင့် မညီသော အကြောင်းအရာ မတင်ပါနှင့်။ တခြားသူ၏ အကောင့်ကို ခွင့်ပြုချက်မရှိဘဲ မသုံးပါနှင့်။',
          ),
          (
            'အကောင့်',
            'အကောင့် လုံခြုံရေးအတွက် စကားဝှက်ကို လျှို့ဝှက်ထားပါ။ စည်းကမ်း ချိုးဖောက်သော အကောင့်များကို ပိတ်ခြင်း သို့မဟုတ် ဖျက်ခြင်း ပြုလုပ်နိုင်ပါသည်။',
          ),
          (
            'တာဝန်ယူမှု',
            'နေရာ၊ လမ်းကြောင်းနှင့် အချိန်ဇယား အချက်အလက်များ မှားယွင်းနိုင်ပါသည်။ ခရီးမသွားမီ ကိုယ်တိုင် စစ်ဆေးပါ။',
          ),
        ]
      : const [
          (
            'Using the app',
            'You can use this app to record trips, share places, and connect with friends. You are responsible for the posts, photos, and comments you publish.',
          ),
          (
            'What not to do',
            'Do not post harmful, deceptive, or unlawful content. Do not use another person\'s account without permission.',
          ),
          (
            'Your account',
            'Keep your password secret. Accounts that break these terms may be suspended or deleted.',
          ),
          (
            'Disclaimer',
            'Place, route, and schedule information may be inaccurate. Check before you travel.',
          ),
        ];

  List<(String, String)> _privacy(bool my) => my
      ? const [
          (
            'စုဆောင်းသော အချက်အလက်',
            'အကောင့် အချက်အလက် (အမည်၊ အီးမေးလ်၊ ပရိုဖိုင်ပုံ)၊ သင် တင်သော ပို့စ်/ခရီးစဉ်/ပုံများ၊ နှင့် app အလုပ်လုပ်ရန် လိုအပ်သော ဆက်တင်များကို သိမ်းဆည်းပါသည်။',
          ),
          (
            'တည်နေရာ',
            'ခရီးစဉ် မှတ်တမ်းတင်ချိန်တွင်သာ တည်နေရာ သုံးပါသည်။ Live မျှဝေခြင်းကို ဆက်တင်တွင် ပိတ်နိုင်ပြီး၊ ပို့စ်များ၏ မြင်နိုင်မှုကို ကိုယ်တိုင် ရွေးနိုင်ပါသည်။',
          ),
          (
            'Contacts',
            'သူငယ်ချင်း ရှာဖွေမှုအတွက် contacts ကို ဖုန်းထဲတွင်သာ hash ပြုလုပ်ပြီး hash များသာ server သို့ ပို့ပါသည်။ အမည်/ဖုန်းနံပါတ် အစစ်များ မပို့ပါ။',
          ),
          (
            'အသိပေးချက်များ',
            'Push အသိပေးချက်အတွက် device token ကို သိမ်းဆည်းပါသည်။ ဆက်တင်တွင် အမျိုးအစားအလိုက် ပိတ်နိုင်ပါသည်။',
          ),
          (
            'သင်၏ ရွေးချယ်ခွင့်',
            'ဆက်တင်တွင် data ထုတ်ယူခြင်း၊ အကောင့် ယာယီ ပိတ်ခြင်းနှင့် အပြီးတိုင် ဖျက်ခြင်းတို့ ပြုလုပ်နိုင်ပါသည်။',
          ),
        ]
      : const [
          (
            'What we collect',
            'Account details (name, email, profile photo), the posts, trips, and photos you publish, and the settings needed for the app to work.',
          ),
          (
            'Location',
            'Location is used while recording a trip. You can turn off live sharing in settings and choose who can see each post.',
          ),
          (
            'Contacts',
            'For friend suggestions, contacts are hashed on your phone and only the hashes are sent to the server. Real names and numbers are never sent.',
          ),
          (
            'Notifications',
            'A device token is stored to send push notifications. You can turn each notification type off in settings.',
          ),
          (
            'Your choices',
            'In settings you can export your data, deactivate your account, or delete it permanently.',
          ),
        ];
}

/// Small helper so legal text follows the app language.
abstract final class AppSettingsLocale {
  static bool isMy(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'my';
}
