import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:torch_light/torch_light.dart';

const navy = Color(0xFF07111F);
const panel = Color(0xFF12263A);
const panel2 = Color(0xFF1A344D);
const teal = Color(0xFF00E5C7);
const blue = Color(0xFF2196F3);
const muted = Color(0xFF9DB2C6);
const denoms = [500, 200, 100, 50, 20, 10];

String tr(String l, String en, String hi, String mr) =>
    l == 'Hindi' ? hi : l == 'Marathi' ? mr : en;
String ttsLoc(String l) =>
    l == 'Hindi' ? 'hi-IN' : l == 'Marathi' ? 'mr-IN' : 'en-IN';
String speechLoc(String l) =>
    l == 'Hindi' ? 'hi_IN' : l == 'Marathi' ? 'mr_IN' : 'en_IN';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DrishtiAI());
}

class DrishtiAI extends StatelessWidget {
  const DrishtiAI({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Drishti AI',
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: navy,
          useMaterial3: true,
          colorScheme: const ColorScheme.dark(primary: teal, surface: panel),
        ),
        home: const AppHome(),
      );
}

class AppHome extends StatefulWidget {
  const AppHome({super.key});
  @override
  State<AppHome> createState() => _AppHomeState();
}

class _AppHomeState extends State<AppHome> {
  final tts = FlutterTts();
  final speech = SpeechToText();
  final battery = Battery();

  String language = 'Marathi';
  double rate = 0.45;
  bool listening = false, speaking = false, manualStop = false, handling = false;
  bool scanning = false, torchOn = false;
  int billAmount = 0;
  int givenAmount = 0;
  int returnExpected = 0;
  int returnGot = 0;
     bool checkingReturn = false; 
    List<int> extractNumbers(String s) {
    const ones = [
      'एक','दोन','तीन','चार','पाच','सहा','सात','आठ','नऊ','दहा',
      'अकरा','बारा','तेरा','चौदा','पंधरा','सोळा','सतरा','अठरा','एकोणीस','वीस',
      'एकवीस','बावीस','तेवीस','चोवीस','पंचवीस','सव्वीस','सत्तावीस','अठ्ठावीस','एकोणतीस','तीस',
      'एकतीस','बत्तीस','तेहतीस','चौतीस','पस्तीस','छत्तीस','सदतीस','अडतीस','एकोणचाळीस','चाळीस',
      'एक्केचाळीस','बेचाळीस','त्रेचाळीस','चव्वेचाळीस','पंचेचाळीस','सेहेचाळीस','सत्तेचाळीस','अठ्ठेचाळीस','एकोणपन्नास','पन्नास',
      'एकावन्न','बावन्न','त्रेपन्न','चौपन्न','पंचावन्न','छप्पन्न','सत्तावन्न','अठ्ठावन्न','एकोणसाठ','साठ',
      'एकसष्ट','बासष्ट','त्रेसष्ट','चौसष्ट','पासष्ट','सहासष्ट','सदुसष्ट','अडुसष्ट','एकोणसत्तर','सत्तर',
      'एकाहत्तर','बाहत्तर','त्र्याहत्तर','चौऱ्याहत्तर','पंचाहत्तर','शहात्तर','सत्याहत्तर','अठ्ठ्याहत्तर','एकोणऐंशी','ऐंशी',
      'एक्याऐंशी','ब्याऐंशी','त्र्याऐंशी','चौऱ्याऐंशी','पंच्याऐंशी','शहाऐंशी','सत्याऐंशी','अठ्ठ्याऐंशी','एकोणनव्वद','नव्वद',
      'एक्याण्णव','ब्याण्णव','त्र्याण्णव','चौऱ्याण्णव','पंच्याण्णव','शहाण्णव','सत्याण्णव','अठ्ठ्याण्णव','नव्याण्णव'
    ];
    const big = {
      'शंभर':100,'एकशे':100,'दोनशे':200,'तीनशे':300,'चारशे':400,
      'पाचशे':500,'सहाशे':600,'सातशे':700,'आठशे':800,'नऊशे':900,
      'हजार':1000,'शे':100,'सौ':100
    };
    var result = <int>[];
    var current = 0;
    for (var token in s.split(RegExp(r'\s+'))) {
      int? v = int.tryParse(token) ?? big[token];
      if (v == null && ones.contains(token)) v = ones.indexOf(token) + 1;
      if (v == null) {
        if (current > 0) { result.add(current); current = 0; }
        continue;
      }
      if ((token == 'शे' || token == 'सौ' || token == 'हजार') && current > 0 && current < 100) {
        current *= v;
      } else if (current >= 100 && v < 100) {
        current += v;
      } else if (current >= 1000 && v >= 100 && v < 1000) {
        current += v;
      } else {
        if (current > 0) result.add(current);
        current = v;
      }
    }
    if (current > 0) result.add(current);
    return result;
  }
  String last = '', lastSpoken = '', scanMsg = 'Bol: "Scan kar"';
  int tab = 0;
  int demoNote = 500;
  List<int> pageStack = [0];
  Map<int, int> counts = {500: 0, 200: 0, 100: 0, 50: 0, 20: 0, 10: 0};
  List<Map<String, dynamic>> history = [];

  CameraController? cam;
  String? photoPath;
  int? lastAmount;
  bool camReady = false;

  int get total => counts.entries.fold(0, (s, e) => s + e.key * e.value);
  int get notes => counts.values.fold(0, (s, v) => s + v);
  String get page =>
      ['Home', 'Scanner', 'Currency', 'History', 'Settings'][tab];

  void goTo(int i) {
    if (tab == i) return;
    pageStack.add(i);
    setState(() => tab = i);
    if (i == 1) autoCapture();
  }

  void goBack() {
    if (pageStack.length > 1) {
      pageStack.removeLast();
      setState(() => tab = pageStack.last);
    } else {
      setState(() => tab = 0);
    }
  }

  @override
  void initState() {
    super.initState();
    loadHistory();
    initVoice();
    initCamera();
  }

  @override
  void dispose() {
    cam?.dispose();
    super.dispose();
  }

  Future<void> loadHistory() async {
    final p = await SharedPreferences.getInstance();
    final d = p.getString('history');
    if (d != null) {
      history = List<Map<String, dynamic>>.from(jsonDecode(d));
      if (mounted) setState(() {});
    }
  }

  Future<void> saveHistory() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('history', jsonEncode(history));
  }
Future<void> initCamera() async {
  try {
    final cams = await availableCameras();
    if (cams.isEmpty) return;
    cam = CameraController(cams[0], ResolutionPreset.high, enableAudio: false);
    await cam!.initialize();
    if (mounted) setState(() => camReady = true);
  } catch (e) {
    if (mounted) setState(() => scanMsg = 'Camera chalu zala nahi');
  }
}

  Future<void> initVoice() async {
    await tts.setLanguage(ttsLoc(language));
    await tts.setSpeechRate(rate);
    await tts.awaitSpeakCompletion(true);
    tts.setCompletionHandler(() {
      speaking = false;
      schedule();
    });
    tts.setErrorHandler((_) {
      speaking = false;
      schedule();
    });
    bool ok = await speech.initialize(
      onStatus: (s) {
        if (s == 'notListening' || s == 'done') {
          listening = false;
          if (mounted) setState(() {});
          schedule();
        }
      },
      onError: (e) {
        listening = false;
        if (mounted) setState(() => last = 'Error: ${e.errorMsg}');
        if (e.errorMsg != 'error_no_match') schedule();
      },
    );
    if (ok) {
      await speak(tr(language, 'Welcome to Drishti AI. Say help.',
          'दृष्टि एआई में स्वागत है। हेल्प बोलें।',
          'दृष्टी AI मध्ये स्वागत आहे. मदतीसाठी हेल्प म्हणा.'));
    }
  }

  Future<void> speak(String msg) async {
    if (!mounted) return;
    lastSpoken = msg;
    speaking = true;
    if (speech.isListening) await speech.stop();
    listening = false;
    if (mounted) setState(() {});
    await tts.setLanguage(ttsLoc(language));
    await tts.setSpeechRate(rate);
    await tts.stop();
    await tts.speak(msg);
  }

  void schedule() {
    if (!mounted || manualStop || speaking || handling || listening || scanning) {
      return;
    }
    Future.delayed(const Duration(milliseconds: 800), startListening);
  }

Future<void> startListening() async {
    if (!mounted || manualStop || speaking || handling || scanning ||
        speech.isListening) return;
    if (!speech.isAvailable && !await speech.initialize()) return;
    setState(() => listening = true);
    await speech.listen(
      localeId: speechLoc(language),
      listenFor: const Duration(seconds: 10),
      pauseFor: const Duration(seconds: 2),
      listenMode: ListenMode.dictation,
      partialResults: true,
      cancelOnError: false,
      onResult: (r) {
        final words = r.recognizedWords.toLowerCase().trim();
        if (words.isNotEmpty && mounted) {
          setState(() => last = r.recognizedWords);
        }
                const keys = [
          'स्कॅन', 'स्कॅन', 'स्कन', 'कॅन कर', 'scan',
          'कॅमेरा', 'कॅमेरा', 'केमेरा', 'कॅमरा',
          'हिस्ट्री', 'हिस्ट्री', 'हिस्टरी', 'हिस्त्री', 'history',
          'सेटिंग', 'setting', 'करन्सी', 'पैसे', 'money',
          'होम', 'home', 'मराठी', 'हिंदी', 'इंग्लिश',
          'थांब', 'stop', 'हेल्प', 'help', 'मदत',
          'किती नोट', 'वेळ', 'time', 'कुठे',
          'टोटल', 'एकूण', 'total', 'सेव्ह', 'save',
          'क्लिअर', 'clear', 'पुन्हा', 'repeat',
          'मागे', 'back', 'बॅक', 'परत',
          'कमी', 'काढ', 'remove', 'minus', 'ऍड', 'add',
          'बॅटरी', 'battery', 'चार्ज', 'तारीख', 'date', 'आज', 'वार',
          'टॉर्च', 'torch', 'लाईट', 'light', 'फ्लॅश',
        ];
        if (words.isNotEmpty &&
    (r.finalResult ||
        keys.any((k) => words.contains(k)) ||
        (words.contains('दिले') &&
            extractNumbers(words).length >= 2) ||
        words.contains('रिटर्न'))) {
  handle(words);
}
      },
    );
  }

  int? findNote(String cmd) {
    final w = {
      'पाचशे': 500, 'दोनशे': 200, 'शंभर': 100,
      'पन्नास': 50, 'वीस': 20, 'दहा': 10
    };
    for (var e in w.entries) {
      if (cmd.contains(e.key)) return e.value;
    }
    for (var d in denoms) {
      if (cmd.contains('$d')) return d;
    }
    return null;
  }

  String notesDetail() {
    final parts = denoms
        .where((d) => counts[d]! > 0)
        .map((d) => '${counts[d]} नोटा $d रुपयांच्या')
        .join(', ');
    return parts.isEmpty ? 'एकही नोट नाही.' : parts;
  }

  Future<void> autoCapture() async {
    if (!camReady || cam == null || scanning) {
      if (!camReady) await speak('कॅमेरा तयार नाही. थोडा वेळ थांबा.');
      return;
    }
    setState(() {
      photoPath = null;
      lastAmount = null;
      scanMsg = 'Note samor dhar... photo ghein';
    });
    await speak(tr(language,
        'Scanner opened. Hold the note. Photo in 3 seconds.',
        'स्कैनर खुला। नोट सामने रखो।',
        'स्कॅनर उघडला. नोट कॅमेरा समोर धर. तीन सेकंदात फोटो घेतो.'));
    await Future.delayed(const Duration(seconds: 3));
    if (tab != 1 || !mounted) return;
    try {
      final photo = await cam!.takePicture();
      setState(() => photoPath = photo.path);
      await speak(tr(language, 'Photo taken. Checking amount.',
          'फोटो लिया। रकम देख रहा हूं।',
          'फोटो घेतला. आता नोट कितीची आहे ते बघतो.'));
      await doScan();
    } catch (e) {
      setState(() => scanMsg = 'Photo gheta ala nahi');
      await speak(tr(language, 'Photo failed. Say scan again.',
          'फोटो नहीं आया।',
          'फोटो घेता आला नाही. नोट सरळ धर आणि परत स्कॅन कर म्हणा.'));
    }
  }
Future<int?> detectAmount(String path) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final text = await recognizer.processImage(
        InputImage.fromFilePath(path));
    String all = text.text.toUpperCase();
    if (all.contains('FIVE HUNDRED')) return 500;
    if (all.contains('TWO HUNDRED')) return 200;
    if (all.contains('ONE HUNDRED')) return 100;
    if (all.contains('FIFTY')) return 50;
    if (all.contains('TWENTY')) return 20;
    if (all.contains('TEN')) return 10;
    final found = RegExp(r'\b(500|200|100|50|20|10)\b')
        .allMatches(all)
        .map((m) => int.parse(m.group(0)!))
        .toList();
    if (found.isEmpty) return null;
    found.sort();
    return found.last;
  } finally {
    recognizer.close();
  }
}

  Future<void> doScan() async {
  setState(() {
    scanning = true;
    scanMsg = 'Amount olakhtoy...';
  });

  int? amount = photoPath == null ? null : await detectAmount(photoPath!);

  if (amount == null) {
    setState(() {
      scanning = false;
      lastAmount = null;
      scanMsg = 'Note olakhli nahi. Note saral samor dhar.';
    });
    await speak('नोट ओळखली नाही. नोट सरळ कॅमेरा समोर धर आणि परत स्कॅन कर म्हणा.');
    return;
  }
  if (checkingReturn) {
    returnGot += amount;
    setState(() {
      scanning = false;
      lastAmount = amount;
      scanMsg = 'Return: ₹$returnGot / ₹$returnExpected';
    });
    if (returnGot < returnExpected) {
      await speak('ही $amount रुपयांची नोट आहे. आतापर्यंत $returnGot रुपये मिळाले. अजून ${returnExpected - returnGot} रुपये कमी आहेत. पुढची नोट स्कॅन करा.');
      await autoCapture();
    } else if (returnGot == returnExpected) {
      checkingReturn = false;
      await speak('ही $amount रुपयांची नोट आहे. एकूण $returnGot रुपये झाले. बरोबर परत मिळाले.');
    } else {
      checkingReturn = false;
      await speak('ही $amount रुपयांची नोट आहे. एकूण $returnGot रुपये झाले. ${returnGot - returnExpected} रुपये जास्त आले आहेत.');
    }
    return;
  }

  setState(() {
    lastAmount = amount;
    counts[amount] = counts[amount]! + 1;
    scanning = false;
    scanMsg = 'Scan zala: ₹$amount chi note';
  });

  history.insert(
      0, {'total': total, 'date': DateTime.now().toIso8601String()});
  await saveHistory();

  await speak('ही $amount रुपयांची नोट आहे. एकूण $total रुपये झाले. एकूण $notes नोटा आहेत. ${notesDetail()}');
   
}


  Future<void> changeLang(String lang) async {
    language = lang;
    if (speech.isListening) await speech.stop();
    await tts.stop();
    listening = speaking = false;
    setState(() {});
    await speak(tr(language, 'Language changed to English.',
        'भाषा हिंदी में बदल दी।', 'भाषा मराठीमध्ये बदलली.'));
  }

  Future<void> handle(String cmd) async {
    if (handling) return;
    handling = true;
    last = cmd;
    if (speech.isListening) await speech.stop();
    listening = false;
    setState(() {});

    try {
      int? note = findNote(cmd);
      bool remove = cmd.contains('कमी') || cmd.contains('काढ') ||
          cmd.contains('remove') || cmd.contains('minus');
            if ((cmd.contains('बिल') || cmd.contains('bill') || cmd.contains('दिले')) &&
          extractNumbers(cmd).length >= 2) {
        var nums = extractNumbers(cmd);
        billAmount = nums[0];
        givenAmount = nums[1];
        returnExpected = givenAmount - billAmount;
        returnGot = 0;
        checkingReturn = false;
        if (returnExpected > 0) {
          await speak('बिल $billAmount रुपये. तुम्ही $givenAmount दिले. $returnExpected रुपये परत घ्यायचे आहेत. पैसे मिळाल्यावर रिटर्न चेक कर म्हणा.');
        } else if (returnExpected == 0) {
          await speak('बिल $billAmount रुपये. बरोबर पैसे दिले. परत काही नाही.');
        } else {
          await speak('बिल $billAmount रुपये आहे. अजून ${-returnExpected} रुपये द्यायचे आहेत.');
        }
      } else if (cmd.contains('रिटर्न') || cmd.contains('return') || cmd.contains('परत चेक')) {
        if (returnExpected <= 0) {
          await speak('आधी बिल सांगा. उदाहरण, बिल 350 आहे 500 दिले.');
        } else {
          checkingReturn = true;
          returnGot = 0;
          await speak('$returnExpected रुपये परत यायला पाहिजेत. एक एक नोट स्कॅन करा.');
          goTo(1);
          
        }
      } else 
      if (cmd.contains('बॅटरी') || cmd.contains('battery') || cmd.contains('चार्ज')) {
        int level = await battery.batteryLevel;
        var state = await battery.batteryState;
        String charging = state == BatteryState.charging ? ' चार्जिंग सुरू आहे.' : '';
        await speak('बॅटरी $level टक्के आहे.$charging');
      } else if (cmd.contains('तारीख') || cmd.contains('date') || cmd.contains('आज') || cmd.contains('वार')) {
        var n = DateTime.now();
        const days = ['सोमवार','मंगळवार','बुधवार','गुरुवार','शुक्रवार','शनिवार','रविवार'];
        const months = ['जानेवारी','फेब्रुवारी','मार्च','एप्रिल','मे','जून','जुलै','ऑगस्ट','सप्टेंबर','ऑक्टोबर','नोव्हेंबर','डिसेंबर'];
        await speak('आज ${days[n.weekday - 1]} आहे. ${n.day} ${months[n.month - 1]} ${n.year}.');
      } else if (cmd.contains('टॉर्च') || cmd.contains('torch') || cmd.contains('लाईट') || cmd.contains('light') || cmd.contains('फ्लॅश')) {
        bool off = cmd.contains('बंद') || cmd.contains('off');
        try {
          if (off || torchOn) {
            await TorchLight.disableTorch();
            torchOn = false;
            await speak('टॉर्च बंद केला.');
          } else {
            await TorchLight.enableTorch();
            torchOn = true;
            await speak('टॉर्च सुरू केला.');
          }
        } catch (e) {
          await speak('टॉर्च सुरू करता आला नाही.');
        }
        setState(() {});
      } else 
      if ((cmd.contains('मागे') || cmd.contains('back') ||
              cmd.contains('बॅक') || cmd.contains('परत')) &&
          !cmd.contains('स्कॅन') && !cmd.contains('स्कॅन') &&
          !cmd.contains('scan')) {
        goBack();
        await speak(tr(language, 'Back to $page page.',
            'वापस $page पेज पर।', 'मागे $page पेजवर आलो.'));
        if (tab == 1) await autoCapture();
      } else if (cmd.contains('स्कॅन') || cmd.contains('स्कॅन') ||
          cmd.contains('स्कन') || cmd.contains('कॅन कर') ||
          cmd.contains('नोट स्कॅन') || cmd.contains('scan') ||
          cmd.contains('कॅमेरा') || cmd.contains('कॅमेरा') ||
          cmd.contains('केमेरा') || cmd.contains('कॅमरा')) {
                if (tab == 1) {
          await autoCapture();
        } else {
          goTo(1);
        }
      } else if (cmd.contains('हिस्ट्री') || cmd.contains('हिस्ट्री') ||
          cmd.contains('हिस्टरी') || cmd.contains('हिस्त्री') ||
          cmd.contains('हिस्टी') || cmd.contains('history')) {
        goTo(3);
        await speak(history.isEmpty
            ? tr(language, 'History opened. It is empty.',
                'हिस्ट्री खाली है।', 'हिस्ट्री उघडली. ती रिकामी आहे.')
            : tr(language,
                'History opened. Last total ${history[0]['total']} rupees.',
                'हिस्ट्री खुली। पिछला टोटल ${history[0]['total']} था।',
                'हिस्ट्री उघडली. शेवटचा टोटल ${history[0]['total']} रुपये होता.'));
      } else if (cmd.contains('सेटिंग') || cmd.contains('setting')) {
        goTo(4);
        await speak(tr(language, 'Settings opened.', 'सेटिंग्स खुली।',
            'सेटिंग्ज उघडले. भाषा बदलायची असेल तर हिंदी कर किंवा इंग्लिश कर म्हणा.'));
      } else if (cmd.contains('करन्सी') || cmd.contains('पैसे') ||
          cmd.contains('money')) {
        goTo(2);
        await speak(tr(language,
            'Money page. Total $total rupees. $notes notes.',
            'मनी पेज। कुल $total रुपये।',
            'पैसे पेज उघडला. एकूण $total रुपये आहेत. $notes नोटा आहेत. ${notesDetail()}'));
      } else if (cmd.contains('होम') || cmd.contains('home')) {
        pageStack = [0];
        setState(() => tab = 0);
        await speak(tr(language, 'Home page.', 'होम पेज।', 'होम पेजवर आलो.'));
      } else if (cmd.contains('मराठी') || cmd.contains('marathi')) {
        await changeLang('Marathi');
      } else if (cmd.contains('हिंदी') || cmd.contains('hindi')) {
        await changeLang('Hindi');
      } else if (cmd.contains('इंग्लिश') || cmd.contains('english')) {
        await changeLang('English');
      } else if (cmd.contains('थांब') || cmd.contains('stop')) {
        manualStop = true;
        await speak('व्हॉइस थांबवला. सुरू करण्यासाठी माईक दाबा.');
        return;
      } else if (cmd.contains('हेल्प') || cmd.contains('help') ||
          cmd.contains('मदत')) {
        await speak(tr(
            language,
            'Say scan, history, settings, back, add 500, total, how many notes, save, clear, time.',
            'बोलें स्कैन, हिस्ट्री, सेटिंग, वापस, टोटल, सेव।',
            'म्हणा स्कॅन कर, हिस्ट्री दाखव, सेटिंग दाखव, मागे, 500 ऍड कर, टोटल सांग, किती नोटा आहेत, सेव्ह कर, वेळ सांग.'));
      } else if (cmd.contains('किती नोट') || cmd.contains('how many')) {
        goTo(2);
        await speak(tr(language, '$notes notes. Total $total rupees.',
            'कुल $notes नोट।',
            'एकूण $notes नोटा आहेत. ${notesDetail()} एकूण $total रुपये.'));
      } else if (cmd.contains('वेळ') || cmd.contains('time')) {
        var n = DateTime.now();
        await speak(tr(language, 'Time is ${n.hour} ${n.minute}.',
            'समय ${n.hour} ${n.minute} है।',
            'वेळ ${n.hour} वाजून ${n.minute} मिनिटे आहेत.'));
      } else if (cmd.contains('कुठे')) {
        await speak(tr(language, 'You are on $page page. Total $total.',
            'आप $page पेज पर हैं।',
            'तू $page पेजवर आहेस. एकूण $total रुपये आहेत.'));
      } else if (note != null && remove) {
        if (counts[note]! > 0) {
          setState(() => counts[note] = counts[note]! - 1);
        }
        goTo(2);
        await speak(tr(language,
            'Removed $note. Total $total. $notes notes left.',
            '$note हटाया। कुल $total।',
            '$note कमी केले. एकूण $total रुपये. $notes नोटा राहिल्या.'));
      } else if (note != null) {
        setState(() => counts[note] = counts[note]! + 1);
        goTo(2);
        await speak(tr(language,
            'Added $note. Total $total rupees. $notes notes.',
            '$note जोड़ा। कुल $total।',
            '$note ऍड केले. एकूण $total रुपये झाले. एकूण $notes नोटा आहेत.'));
      } else if (cmd.contains('टोटल') || cmd.contains('एकूण') ||
          cmd.contains('total')) {
        goTo(2);
        await speak(tr(language, 'Total is $total rupees. $notes notes.',
            'कुल $total रुपये हैं।',
            'एकूण $total रुपये आहेत. $notes नोटा आहेत. ${notesDetail()}'));
      } else if (cmd.contains('सेव्ह') || cmd.contains('save')) {
        if (total == 0) {
          await speak(tr(language, 'Nothing to save.', 'कुछ नहीं है।',
              'सेव्ह करायला काहीच नाही.'));
        } else {
          history.insert(
              0, {'total': total, 'date': DateTime.now().toIso8601String()});
          await saveHistory();
          goTo(3);
          await speak(tr(language,
              'Saved $total rupees to history.',
              '$total सेव किया।',
              '$total रुपये हिस्ट्रीमध्ये सेव्ह केले. हिस्ट्री पेज उघडला.'));
        }
      } else if (cmd.contains('क्लिअर') || cmd.contains('clear')) {
        setState(() => counts.updateAll((k, v) => 0));
        goTo(2);
        await speak(tr(language, 'Cleared. Total zero.', 'साफ किया।',
            'क्लिअर केले. टोटल शून्य झाला.'));
      } else if (cmd.contains('पुन्हा') || cmd.contains('repeat')) {
        await speak(lastSpoken);
      } else {
        await speak(tr(language, 'Not understood. Say help.',
            'समझ नहीं आया। हेल्प बोलें।', 'समजले नाही. हेल्प म्हणा.'));
      }
    } finally {
      handling = false;
      if (mounted) setState(() {});
      if (!manualStop) schedule();
    }
  }
  @override
  Widget build(BuildContext c) {
    final pages = [_home(), _scanner(), _currency(), _historyPage(), _settings()];
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFF0B2138), navy],
          ),
        ),
        child: SafeArea(
          child: Column(children: [_header(), Expanded(child: pages[tab])]),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: GestureDetector(
        onTap: () async {
          if (listening) {
            manualStop = true;
            await speech.stop();
            setState(() => listening = false);
          } else {
            manualStop = false;
            startListening();
          }
        },
        child: Container(
          width: 76, height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
                colors: listening
                    ? [Colors.redAccent, Colors.orange]
                    : [teal, blue]),
            boxShadow: [
              BoxShadow(
                  color: (listening ? Colors.red : teal).withOpacity(0.55),
                  blurRadius: 28, spreadRadius: 4)
            ],
          ),
          child: Icon(listening ? Icons.mic : Icons.mic_none,
              size: 38, color: Colors.white),
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        color: panel, notchMargin: 8,
        shape: const CircularNotchedRectangle(),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _nav(0, Icons.home_rounded, 'Home'),
          _nav(1, Icons.qr_code_scanner_rounded, 'Scan'),
          const SizedBox(width: 70),
          _nav(2, Icons.currency_rupee_rounded, 'Money'),
          _nav(3, Icons.history_rounded, 'History'),
        ]),
      ),
    );
  }

  Widget _nav(int i, IconData icon, String label) {
    bool sel = tab == i;
    return InkWell(
      onTap: () => goTo(i),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: sel ? teal : muted, size: 26),
          Text(label, style: TextStyle(color: sel ? teal : muted, fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
        child: Row(children: [
          if (tab != 0)
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: teal),
              onPressed: goBack,
            ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [teal, blue]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.visibility_rounded,
                color: Colors.white, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Drishti AI',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                Text(page, style: const TextStyle(color: muted, fontSize: 13)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings_rounded, color: muted),
            onPressed: () => goTo(4),
          ),
        ]),
      );

  Widget _card(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: panel.withOpacity(0.9),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
        ),
        child: child,
      );

  Widget _home() => ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xFF00BFA5), Color(0xFF1565C0), Color(0xFF283593)],
              ),
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(color: teal.withOpacity(0.35),
                    blurRadius: 30, offset: const Offset(0, 14))
              ],
            ),
            child: Column(children: [
              const Text('👋  Namaskar!',
                  style: TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 6),
              const Text('Mi Drishti AI',
                  style: TextStyle(color: Colors.white, fontSize: 32,
                      fontWeight: FontWeight.bold)),
              const Text('Tuza voice currency assistant',
                  style: TextStyle(color: Colors.white70, fontSize: 15)),
              const SizedBox(height: 24),
              Container(
                width: 150, height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.16),
                  border: Border.all(
                      color: listening ? Colors.redAccent : Colors.white,
                      width: 3),
                ),
                child: Center(
                  child: Container(
                    width: 112, height: 112,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, color: Colors.white),
                    child: Icon(
                      speaking
                          ? Icons.volume_up_rounded
                          : listening
                              ? Icons.mic_rounded
                              : Icons.visibility_rounded,
                      size: 58,
                      color: listening
                          ? Colors.redAccent
                          : const Color(0xFF00897B),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                speaking
                    ? '🔊  Speaking...'
                    : listening
                        ? '🎤  Listening...'
                        : '✅  Voice Ready',
                style: const TextStyle(color: Colors.white, fontSize: 24,
                    fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  last.isEmpty
                      ? 'Bol:  "Scan kar"   •   "History dakhv"'
                      : 'Tu mhanalas:  $last',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _bigStat('💰 Total', '₹$total',
                const [Color(0xFF00E5C7), Color(0xFF00BFA5)])),
            const SizedBox(width: 12),
            Expanded(child: _bigStat('💵 Notes', '$notes',
                const [Color(0xFF42A5F5), Color(0xFF5E35B1)])),
          ]),
          const SizedBox(height: 24),
          const Text('Bolun kay karu shakto?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _feature(Icons.qr_code_scanner_rounded, 'Scan kar',
              'Scanner open kar', Colors.tealAccent, () => goTo(1)),
          _feature(Icons.history_rounded, 'History dakhv',
              'History page open kar', Colors.purpleAccent, () => goTo(3)),
          _feature(Icons.settings_rounded, 'Setting dakhv',
              'Settings open kar', Colors.amberAccent, () => goTo(4)),
          _feature(Icons.payments_rounded, 'Paise dakhv',
              'Total ani notes dakhv', Colors.lightBlueAccent, () => goTo(2)),
          _feature(Icons.arrow_back_rounded, 'Maghe',
              'Aadhi chya page var ja', Colors.redAccent, goBack),
        ],
      );

  Widget _bigStat(String title, String value, List<Color> colors) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white70, fontSize: 15)),
          const SizedBox(height: 6),
          Text(value,
              style: const TextStyle(color: Colors.white, fontSize: 34,
                  fontWeight: FontWeight.bold)),
        ]),
      );

  Widget _feature(IconData icon, String title, String sub, Color color,
          VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: _card(Row(children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('"$title"',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                  Text(sub, style: const TextStyle(color: muted)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: muted, size: 18),
          ])),
        ),
      );

  Widget _scanner() => ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
        children: [
          _card(Column(children: [
            Container(
              width: 300, height: 300,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                    color: scanning ? Colors.orangeAccent : teal, width: 3),
                color: navy,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: photoPath != null
                        ? Image.file(File(photoPath!), fit: BoxFit.cover)
                        : camReady && cam != null
                            ? CameraPreview(cam!)
                            : const Center(
                                child: CircularProgressIndicator(color: teal)),
                  ),
                  if (lastAmount != null)
                    Positioned(
                      left: 12, right: 12, bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [Color(0xFF00BFA5), Color(0xFF1565C0)]),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(children: [
                          Text('₹$lastAmount',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 40,
                                  fontWeight: FontWeight.bold)),
                          Text('Total: ₹$total  •  $notes notes',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 15)),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text('Currency Scanner',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(scanMsg,
                textAlign: TextAlign.center,
                style: const TextStyle(color: muted, fontSize: 16)),
            const SizedBox(height: 12),
            Text('Total: ₹$total  •  $notes notes',
                style: const TextStyle(
                    color: teal, fontSize: 18, fontWeight: FontWeight.bold)),
          ])),
          const SizedBox(height: 16),
          const Text('Demo sathi note nivad:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10, runSpacing: 10,
            children: denoms.map((d) {
              bool sel = demoNote == d;
              return GestureDetector(
                onTap: () => setState(() {
                  demoNote = d;
                  scanMsg = '₹$d chi note nivadli. Bol: "Scan kar"';
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: sel ? teal : panel2,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text('₹$d',
                      style: TextStyle(
                          color: sel ? Colors.black : Colors.white,
                          fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: teal, foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: scanning ? null : autoCapture,
            icon: const Icon(Icons.camera_alt_rounded),
            label: Text(scanning ? 'Scanning...' : 'Photo Ghe + Scan Kar',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
        ],
      );

  Widget _currency() => ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
        children: [
          if (lastAmount != null && photoPath != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                children: [
                  Image.file(File(photoPath!),
                      height: 200, width: double.infinity, fit: BoxFit.cover),
                  Positioned(
                    left: 12, bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text('Scan: ₹$lastAmount chi note',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 18,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF00897B), blue]),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Total Amount', style: TextStyle(color: Colors.white70)),
              Text('₹$total',
                  style: const TextStyle(fontSize: 42,
                      fontWeight: FontWeight.bold, color: Colors.white)),
              Text('$notes notes  •  ${notesDetail()}',
                  style: const TextStyle(color: Colors.white70)),
            ]),
          ),
          const SizedBox(height: 16),
          ...denoms.map((d) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _card(Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: teal.withOpacity(0.15),
                    child: Text('₹$d',
                        style: const TextStyle(color: teal,
                            fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('₹$d Note',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.bold)),
                        Text('${counts[d]} x ₹$d = ₹${d * counts[d]!}',
                            style: const TextStyle(color: muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline,
                        color: Colors.redAccent),
                    onPressed: () {
                      if (counts[d]! > 0) {
                        setState(() => counts[d] = counts[d]! - 1);
                      }
                    },
                  ),
                  Text('${counts[d]}',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.add_circle, color: teal),
                    onPressed: () => setState(() => counts[d] = counts[d]! + 1),
                  ),
                ])),
              )),
        ],
      );

  Widget _historyPage() => history.isEmpty
      ? const Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.history_rounded, size: 80, color: muted),
            SizedBox(height: 14),
            Text('No history yet', style: TextStyle(color: muted, fontSize: 18)),
            Text('Bol: "Save kar"', style: TextStyle(color: muted)),
          ]),
        )
      : ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
          itemCount: history.length,
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _card(Row(children: [
              const CircleAvatar(
                backgroundColor: panel2,
                child: Icon(Icons.receipt_long_rounded, color: teal),
              ),
              const SizedBox(width: 14),
              Expanded(
                  child: Text('₹${history[i]['total']}',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold))),
              Text(history[i]['date'].toString().substring(0, 10),
                  style: const TextStyle(color: muted)),
            ])),
          ),
        );

  Widget _settings() => ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
        children: [
          const Text('Language',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ...['Marathi', 'Hindi', 'English'].map((l) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: () => changeLang(l),
                  child: _card(Row(children: [
                    Icon(
                        language == l
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: teal),
                    const SizedBox(width: 14),
                    Text(l, style: const TextStyle(fontSize: 18)),
                  ])),
                ),
              )),
          const SizedBox(height: 10),
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Speech Rate: ${rate.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            Slider(value: rate, min: 0.2, max: 0.8, activeColor: teal,
                onChanged: (v) => setState(() => rate = v)),
          ])),
        ],
      );
}