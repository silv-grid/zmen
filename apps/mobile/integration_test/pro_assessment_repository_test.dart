// Characterization tests for ProAssessmentRepository against the real Firebase
// Emulator Suite (ELE-23). Run on an Android emulator; the host's emulators
// are at 10.0.2.2.
//
// Wiring lives here, not in app code, so the tests run on tag
// `baseline-handoff`. Only the `demo-zmen` project is ever used; the test
// fails before touching anything if the app resolves to another project.

import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/data/repositories/pro_assessment_repository.dart';

const _host = '10.0.2.2';
const _authPort = 9099;
const _firestorePort = 8080;
const _projectId = 'demo-zmen';

const _expectedAssessmentKeys = {
  'assessmentType',
  'classificationResult',
  'phLevel',
  'spermConcentration',
  'viscosity',
  'abnormalCount',
  'abnormalParameters',
  'scoringVersion',
  'createdAt',
};

const _expectedHistoryKeys = {
  'entryType',
  'title',
  'result',
  'resultBadge',
  'sourceCollection',
  'sourceId',
  'createdAt',
};

Future<void> _emulatorRequest(String method, int port, String path) async {
  final client = HttpClient();
  try {
    final request = await client.openUrl(
      method,
      Uri.parse('http://$_host:$port$path'),
    );
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != 200) {
      throw StateError('$method $path returned ${response.statusCode}');
    }
  } finally {
    client.close();
  }
}

Future<void> _clearEmulators() async {
  await _emulatorRequest(
    'DELETE',
    _firestorePort,
    '/emulator/v1/projects/$_projectId/databases/(default)/documents',
  );
  await _emulatorRequest(
    'DELETE',
    _authPort,
    '/emulator/v1/projects/$_projectId/accounts',
  );
}

/// Marks the account as email-verified through the Auth emulator's admin API,
/// as the rules require (`request.auth.token.email_verified`).
Future<void> _verifyEmail(String uid) async {
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse(
        'http://$_host:$_authPort/identitytoolkit.googleapis.com/v1/'
        'projects/$_projectId/accounts:update',
      ),
    );
    request.headers
      ..set('Authorization', 'Bearer owner')
      ..contentType = ContentType.json;
    request.write(jsonEncode({'localId': uid, 'emailVerified': true}));
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != 200) {
      throw StateError('accounts:update returned ${response.statusCode}');
    }
  } finally {
    client.close();
  }
}

int _emailCounter = 0;

Future<User> _signUp({required bool verified}) async {
  final auth = FirebaseAuth.instance;
  final cred = await auth.createUserWithEmailAndPassword(
    email: 'qa${_emailCounter++}@example.test',
    password: 'password-123',
  );
  final user = cred.user!;
  if (verified) {
    await _verifyEmail(user.uid);
    // Refresh so the ID token carries email_verified: true.
    await user.getIdToken(true);
    await user.reload();
  }
  return FirebaseAuth.instance.currentUser!;
}

Future<void> _save(
  ProAssessmentRepository repo, {
  String result = 'Normal',
  double? viscosity = 45.0,
}) {
  return repo.save(
    classificationResult: result,
    phLevel: 7.2,
    spermConcentration: 61.0,
    viscosity: viscosity,
    abnormalCount: 1,
    abnormalParameters: const ['pH Level'],
  );
}

CollectionReference<Map<String, dynamic>> _sub(String uid, String name) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection(name);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late ProAssessmentRepository repo;

  setUpAll(() async {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: '1:000000000000:android:0000000000000000',
        messagingSenderId: '000000000000',
        projectId: _projectId,
      ),
    );
    // Fail fast: never run against anything but the demo project.
    expect(Firebase.app().options.projectId, _projectId);
    await FirebaseAuth.instance.useAuthEmulator(_host, _authPort);
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
  });

  setUp(() async {
    await FirebaseAuth.instance.signOut();
    await _clearEmulators();
    repo = ProAssessmentRepository(
      firestore: FirebaseFirestore.instance,
      auth: FirebaseAuth.instance,
    );
  });

  group('save', () {
    testWidgets('writes one pro_assessments doc and one history doc with the '
        'schema fields', (tester) async {
      final user = await _signUp(verified: true);

      await _save(repo);

      final assessments = await _sub(user.uid, 'pro_assessments').get();
      final history = await _sub(user.uid, 'history').get();
      expect(assessments.docs, hasLength(1));
      expect(history.docs, hasLength(1));

      final a = assessments.docs.single.data();
      expect(a.keys.toSet(), _expectedAssessmentKeys);
      expect(a['assessmentType'], 'pro_assessment');
      expect(a['classificationResult'], 'Normal');
      expect(a['phLevel'], 7.2);
      expect(a['spermConcentration'], 61.0);
      expect(a['viscosity'], 45.0);
      expect(a['abnormalCount'], 1);
      expect(a['abnormalParameters'], ['pH Level']);
      expect(a['scoringVersion'], 'pro-assessment-v1');
      expect(a['createdAt'], isA<Timestamp>());

      final h = history.docs.single.data();
      expect(h.keys.toSet(), _expectedHistoryKeys);
      expect(h['entryType'], 'pro_assessment');
      expect(h['title'], 'ZMEN PRO Assessment');
      expect(h['result'], 'Normal');
      expect(h['resultBadge'], 'low');
      expect(h['sourceCollection'], 'pro_assessments');
      expect(h['sourceId'], assessments.docs.single.id);
      expect(h['createdAt'], isA<Timestamp>());
    });

    testWidgets('both docs carry the same server timestamp, as one batch '
        'commit', (tester) async {
      final user = await _signUp(verified: true);

      await _save(repo);

      final a = (await _sub(user.uid, 'pro_assessments').get()).docs.single;
      final h = (await _sub(user.uid, 'history').get()).docs.single;
      expect(h.data()['createdAt'], a.data()['createdAt']);
    });

    testWidgets('maps BPH to a high badge and anything else to unknown', (
      tester,
    ) async {
      final user = await _signUp(verified: true);

      await _save(repo, result: 'BPH');
      await _save(repo, result: 'Something else');

      final badges = {
        for (final d in (await _sub(user.uid, 'history').get()).docs)
          d.data()['result']: d.data()['resultBadge'],
      };
      expect(badges, {'BPH': 'high', 'Something else': 'unknown'});
    });

    testWidgets('a skipped viscosity is stored as null, never 0', (
      tester,
    ) async {
      final user = await _signUp(verified: true);

      await _save(repo, viscosity: null);

      final a = (await _sub(user.uid, 'pro_assessments').get()).docs.single
          .data();
      expect(a.containsKey('viscosity'), isTrue);
      expect(a['viscosity'], isNull);
    });

    testWidgets('an unverified user is rejected and neither doc is written', (
      tester,
    ) async {
      final user = await _signUp(verified: false);

      await expectLater(
        _save(repo),
        throwsA(
          isA<FirebaseException>().having(
            (e) => e.code,
            'code',
            'permission-denied',
          ),
        ),
      );

      expect((await _sub(user.uid, 'pro_assessments').get()).docs, isEmpty);
      expect((await _sub(user.uid, 'history').get()).docs, isEmpty);
    });

    testWidgets('signed out, save throws a StateError and writes nothing', (
      tester,
    ) async {
      await expectLater(
        _save(repo),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'Cannot save a result while signed out.',
          ),
        ),
      );
    });
  });

  group('watchHistory', () {
    testWidgets('orders by createdAt descending, defaults to 20 and respects '
        'limit', (tester) async {
      await _signUp(verified: true);
      for (var i = 1; i <= 22; i++) {
        await _save(repo, result: 'R${i.toString().padLeft(2, '0')}');
        // Server timestamps have millisecond resolution; keep them distinct.
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      final all = await repo.watchHistory().first;
      expect(all, hasLength(20));
      expect(all.first.result, 'R22');
      expect(all.last.result, 'R03');
      expect(
        all.map((e) => e.result).toList(),
        [for (var i = 22; i >= 3; i--) 'R${i.toString().padLeft(2, '0')}'],
      );

      final three = await repo.watchHistory(limit: 3).first;
      expect(three.map((e) => e.result), ['R22', 'R21', 'R20']);
    });

    testWidgets('maps entries to HistoryEntry with the source id', (
      tester,
    ) async {
      final user = await _signUp(verified: true);
      await _save(repo, result: 'BPH');

      final entries = await repo.watchHistory().first;
      final assessmentId =
          (await _sub(user.uid, 'pro_assessments').get()).docs.single.id;

      expect(entries, hasLength(1));
      final HistoryEntry e = entries.single;
      expect(e.title, 'ZMEN PRO Assessment');
      expect(e.result, 'BPH');
      expect(e.resultBadge, 'high');
      expect(e.sourceId, assessmentId);
      expect(e.createdAt, isNotNull);
    });

    testWidgets('only returns the signed-in user\'s entries', (tester) async {
      await _signUp(verified: true);
      await _save(repo, result: 'first-user');
      await FirebaseAuth.instance.signOut();
      await _signUp(verified: true);

      expect(await repo.watchHistory().first, isEmpty);
    });

    testWidgets('signed out, emits one empty list', (tester) async {
      expect(await repo.watchHistory().first, isEmpty);
    });
  });

  group('getAssessment', () {
    testWidgets('returns the saved doc by the history sourceId', (
      tester,
    ) async {
      final user = await _signUp(verified: true);
      await _save(repo, result: 'BPH', viscosity: null);

      final h = (await _sub(user.uid, 'history').get()).docs.single.data();
      final data = await repo.getAssessment(h['sourceId'] as String);

      expect(data, isNotNull);
      expect(data!['classificationResult'], 'BPH');
      expect(data['viscosity'], isNull);
      expect(data.keys.toSet(), _expectedAssessmentKeys);
    });

    testWidgets('an unknown id returns null', (tester) async {
      await _signUp(verified: true);

      expect(await repo.getAssessment('does-not-exist'), isNull);
    });

    testWidgets('signed out, returns null', (tester) async {
      expect(await repo.getAssessment('anything'), isNull);
    });
  });
}
