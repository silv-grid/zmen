# -*- coding: utf-8 -*-
"""All ZMEN text for the two documents. Citation numbers refer to the
References list at the bottom of this file. Every on-screen label is
quoted exactly as it appears in apps/mobile/lib of kuulaid/zmen@dd00aa9."""

AUTHOR1 = "Ersando, Aaron Gabriel H."
AUTHOR2 = "Navarro, Francine Nicole"
SECTION = "BSCpE – 3B"
YEAR = "Academic Year 2026 – 2027"

DOC = {
    "title": "ZMEN: AT-HOME MALE FERTILITY AND PROSTATE SCREENING APP",
    "author1": AUTHOR1,
    "author2": AUTHOR2,
    "section": SECTION,
    "year": YEAR,

    # ------------------------------------------------------- I. overview
    "overview": [
        "Checking male reproductive health in the Philippines usually means a clinic visit, a laboratory "
        "semen analysis and a specialist consultation. Many men delay this because of cost, distance and "
        "embarrassment, so problems such as a low sperm concentration or an enlarged prostate (benign "
        "prostatic hyperplasia, or BPH) are found late. The World Health Organization estimates that about "
        "one in six adults worldwide experiences infertility in their lifetime [1], and its 2021 laboratory "
        "manual sets the reference values a semen sample is compared against, such as a pH of at least 7.2 "
        "and a sperm concentration of at least 16 million per milliliter [2]. At-home testing kits with pH "
        "strips and USB microscopes already exist, but they leave the user to judge strip colors and "
        "microscope images alone, keep no record of past results, and give no idea of what to do next.",

        "To address these problems, ZMEN will be developed as a mobile application that turns an at-home "
        "testing kit into a guided screening under the line \"Screening support only, not a diagnosis.\" "
        "The main feature is ZMEN PRO, a three-phase test: the user photographs a pH strip placed on the "
        "calibration card, photographs the semen sample through a USB microscope, and optionally enters a "
        "viscosity reading on a slider. Each photo is sent to the ZMEN AI server, which reads the pH from "
        "the strip colors, counts sperm cells with a detection model and estimates the concentration, and a "
        "random forest classifier then combines the three values into a Normal or BPH screening result. The "
        "report shows the result beside each biomarker and its WHO 2021 reference [2], and the assessment is "
        "saved to the user's History so that Home can show the last check, a week strip and pH and sperm "
        "concentration trend charts. A Care tab finds nearby hospitals, urology clinics and fertility "
        "centers on a map with Call and Directions actions, and Settings holds the profile, a link to the "
        "same facility finder, a text testing guide and the privacy terms.",

        "The application uses Flutter for Android development [3] and Firebase for accounts and data. Users "
        "register and sign in with email and password through Firebase Authentication [4], and the main "
        "interface opens only after the email is verified. Profiles, assessments and history entries are "
        "stored in Cloud Firestore [5] under the signed-in user's own path, and Firestore Security Rules [6] "
        "allow only the owner to read them and never allow a saved result to be edited or deleted. The "
        "inference server is a FastAPI application [7] that runs a TensorFlow Lite detector [8], an ONNX "
        "Runtime classifier [9] and an OpenCV pH color reader; it keeps no images and writes nothing to the "
        "database. Facilities come from OpenStreetMap through the Overpass API [10]. The system includes an "
        "authentication gate, a persistent five-slot navigation bar (Home, History, Test, Care, Settings), "
        "teal-accented cards with Plus Jakarta Sans and Inter type, and screens that follow usability "
        "practices such as visibility of system status and error recovery [11]. The final outcome will be an "
        "Android application that helps Filipino men screen at home with confidence and know where to seek "
        "care. The application will also be documented through its personas, user interface design, system "
        "architecture, database schema, setup instructions and test cases as required by the project "
        "guidelines.",
    ],

    # ------------------------------------------------------ II. personas
    "personas_intro":
        "ZMEN will primarily target adult men in the Philippines who own or plan to buy an at-home testing "
        "kit and want a private first look at their reproductive health before, or while, seeing a doctor. "
        "Because the product is screening support rather than diagnosis, the personas below are built around "
        "guidance during the test, tracking results over time, and finding follow-up care. The personas are "
        "fictional composites derived from the app's features and the Philippine health-care context. The "
        "following personas represent the intended users of the application:",
    "personas": [
        {
            "title": "PERSONA 1 – First-Time Home Tester",
            "lines": [
                "Profile: A 32-year-old office worker in Bulacan who bought a ZMEN kit after a year of trying to "
                "conceive with his partner and has never had a semen analysis.",
                "Needs: Clear instructions for preparing and collecting the sample, confidence that the photos "
                "are taken correctly, and a result he can understand without medical terms.",
                "Common Problems: Unsure how long to abstain or how to collect the sample, cannot tell what a pH "
                "strip color means, and worries about where his photos go.",
                "How the System Helps: The application will provide a Before You Begin checklist, a guided "
                "three-phase capture with a Card Guide Help sheet and links to the testing guide, a report "
                "that explains each value against its WHO 2021 reference, and a privacy page stating that "
                "photos are analyzed, not stored.",
            ],
        },
        {
            "title": "PERSONA 2 – Returning User Tracking Progress",
            "lines": [
                "Profile: A 45-year-old tricycle operator whose doctor asked him to watch for prostate changes "
                "and who repeats the test every few weeks.",
                "Needs: To see whether his pH and sperm concentration are improving over time and to reopen an "
                "earlier report during a consultation.",
                "Common Problems: Paper notes get lost, numbers from different weeks are hard to compare, and he "
                "forgets when he last tested.",
                "How the System Helps: The application will provide a History grouped by date, a Home screen with "
                "the last check and a week strip, pH and sperm concentration trend charts with the WHO lower "
                "reference line, and a View report action that reopens the saved assessment.",
            ],
        },
        {
            "title": "PERSONA 3 – User Seeking Follow-Up Care",
            "lines": [
                "Profile: A 50-year-old returning overseas worker whose result was flagged as BPH and who does "
                "not know which kind of clinic to visit.",
                "Needs: The nearest urologist, hospital or fertility center, a phone number to call, and "
                "directions, explained in plain language.",
                "Common Problems: Does not know the difference between a urology clinic and a general hospital, "
                "has little time to search, and may have location services switched off.",
                "How the System Helps: The application will provide a Find Nearby Urologists & Clinics action on "
                "the report that opens the Care tab with the matching filter, a map and a list sorted by "
                "distance, Call and Directions buttons, and a Browse the map instead option when location is "
                "denied.",
            ],
        },
    ],
    "personas_outro":
        "Overall, the application will be designed for first-time testers, returning users and men who need "
        "follow-up care, all of whom need a private and convenient way to screen at home, keep their results "
        "and find a clinic. The interface will prioritize simplicity and reassurance so that users can perform "
        "frequent tasks such as starting a test, capturing a photo, reading a report and opening the map with "
        "minimal steps. This supports the guideline's requirement for a custom, cohesive and intuitive user "
        "interface and experience.",

    # ---------------------------------------------------- III. wireframes
    "wireframes_intro":
        "The ZMEN UI wireframe collection illustrates the mobile user flow for registering, running a guided "
        "test, reading results and finding care. An authentication gate routes signed-out users to the Login "
        "screen, where they can sign in with email and password or open Sign Up to create an account. Newly "
        "registered users are sent to the Verify Email screen, which checks the account every few seconds "
        "and continues on its own once the link in the email is opened. Once verified, users enter the main "
        "shell, which provides a persistent bottom navigation bar with Home, History, Care and Settings tabs "
        "and a central Test button. Home shows a greeting, a week strip, the last check, Test Now and Buy "
        "Testing Kit tiles, a Consult a Doctor card and two trend charts. Test Now opens the Before You Begin "
        "checklist and then the three capture phases: pH Strip Scan, Semen Image Processing and Viscosity. "
        "The Test complete screen saves the result and opens the Reports screen, which shows the screening "
        "result, the biomarker breakdown with WHO 2021 references and a Find Nearby Urologists & Clinics "
        "action. History lists past reports by date, Care shows a map and a list of nearby facilities, and "
        "Settings holds the profile, the Help & Testing Guide and Privacy & Terms. The screen list below "
        "gives each figure, where the screen is reached from, and its key elements.",
    "figures": [
        {"file": 'wf01_login.png', "caption": 'Login Screen',
         "text": 'The first screen for signed-out users. Existing users sign in with their email and password; a Sign Up button leads to registration, and a failed sign-in shows the Firebase error in a notice.'},
        {"file": 'wf02_signup.png', "caption": 'Sign Up Screen',
         "text": 'New users enter a username, an email, a password of at least six characters and a matching confirmation. Firebase Authentication creates the account, the profile is written, and the verification email is sent.'},
        {"file": 'wf03_verify_email.png', "caption": 'Verify Email Screen',
         "text": 'Shown until the email address is confirmed. It names the address, offers Open my email app and Resend email, re-checks the account every three seconds, and opens Home on its own once verified.'},
        {"file": 'wf04_home.png', "caption": 'Home Screen',
         "text": 'The main view: a greeting with an avatar, a swipeable week strip marking test days, the days since the last check, Test Now and Buy Testing Kit tiles, a Consult a Doctor card, and the pH Level and Sperm Concentration trend cards.'},
        {"file": 'wf05_before_you_begin.png', "caption": 'Before You Begin Screen',
         "text": "Opened by Test Now. Four reminder cards cover abstinence, clean collection, liquefaction time and lighting. A confirmation checkbox must be ticked before I'm Ready to Start is enabled."},
        {"file": 'wf06_ph_strip.png', "caption": 'pH Strip Scan Screen',
         "text": 'Phase one of three. Opening it pings the AI server to wake a sleeping host. The user captures the strip on the calibration card or picks a photo from the gallery, then Continue sends it for reading.'},
        {"file": 'wf07_semen_image.png', "caption": 'Semen Image Processing Screen',
         "text": 'Phase two uses the same layout for the microscope photo of the sample. The server counts the sperm cells and returns the concentration in million per milliliter.'},
        {"file": 'wf08_viscosity.png', "caption": 'Viscosity Screen',
         "text": 'Phase three is optional: a 0 to 100 slider with Finish Test, or Skip This Step. The values are classified and the Test complete screen saves the result and enables View Results; a failed save offers Retry.'},
        {"file": 'wf09_report.png', "caption": 'Reports Screen',
         "text": 'The analysis report: the date, a Normal Screening Result or BPH Flagged card, the Biomarker Breakdown against WHO 2021 references, a disclaimer, and Recommended Actions with Find Nearby Urologists & Clinics.'},
        {"file": 'wf10_history.png', "caption": 'History Screen',
         "text": 'Past tests grouped by day, newest first. Each card shows the time, the result badge, pH, sperm count and viscosity (Not recorded when skipped), with a View report link that reopens the saved report.'},
        {"file": 'wf11_find_hospital.png', "caption": 'Find A Hospital Screen',
         "text": 'The Care tab: a facility name search, All Nearby, Urology, General Hospital and Fertility chips, an OpenStreetMap map with markers, and a Nearby Centers list sorted by distance with Call and Directions.'},
        {"file": 'wf12_account_settings.png', "caption": 'Account Settings Screen',
         "text": "Shows the user's avatar, name and email with an Edit Profile link, then rows for Find a Hospital & Clinics, Help & Testing Guide and Privacy & Terms, and a Log Out button."},
        {"file": 'wf13_edit_profile.png', "caption": 'Edit Profile Screen',
         "text": 'The user picks one of twelve avatars or keeps the initials, edits the username, an optional age from 1 to 120 and an address, then taps Save Changes or Cancel. The email is read-only.'},
        {"file": 'wf14_help.png', "caption": 'Help & Testing Guide Screen',
         "text": 'Seven expandable text topics: before you begin, testing pH, the semen sample photo, viscosity, reading your results, tips for clear photos, and finding a hospital or doctor.'},
        {"file": 'wf15_privacy_terms.png', "caption": 'Privacy And Terms Screen',
         "text": 'Key privacy highlights (scan photos are analyzed, not stored; only numbers are saved), the scope and medical disclaimer, the data collected and how location is used, with a Return button.'},
    ],

    # --------------------------------------------------- IV. architecture
    "arch_intro":
        "The system architecture for ZMEN is structured into a Flutter mobile client and three independent "
        "back-end services that the client coordinates: Firebase, the ZMEN AI server and OpenStreetMap. The "
        "Flutter app is organized into four layers with one-way dependencies. The Presentation layer contains "
        "the 18 screens and the shared widgets and theme. The Navigation and flow-state layer holds the "
        "authentication gate, the main shell with its tab navigators and the TestFlowState that carries the "
        "three measurements between phases. The Domain layer holds pure logic such as the WHO 2021 reference "
        "checks and the facility relevance rules that choose a Care filter from a result. The Data layer "
        "contains the repositories, the AI client and the services. On the cloud side, Firebase Authentication "
        "issues the identity of the signed-in user and Cloud Firestore stores profiles, assessments and "
        "history under that user's path; access is limited by security rules [6]. The AI server is a "
        "stateless FastAPI application [7] that answers three requests, detect-ph, sperm-count and predict, "
        "and never touches the database. OpenStreetMap supplies facilities through Overpass [10], a one-time "
        "reverse geocode of the device location through Nominatim, and the map tiles. No screen reads or "
        "writes Firestore directly; every operation passes through a repository.",
    "arch_text":
        "ZMEN follows a layered architecture in which each layer depends only on the one below it. The "
        "Presentation layer holds the screens and the shared widgets. It reads state from the Navigation "
        "layer, which gates the app on the Firebase session and verification status, keeps one navigator per "
        "tab, and carries the pH, concentration and viscosity values through the test. The Domain layer "
        "compares each value with its WHO 2021 reference and decides which facility filter a result should "
        "open. The Data layer contains the repositories and services that read and write data. It connects "
        "to Firebase Authentication and Cloud Firestore for accounts and records, to the AI server for the "
        "three inference calls with an X-API-Key header (a five-second health ping, sixty-second uploads), "
        "and to OpenStreetMap for facilities, the address lookup and tiles. The sperm detector reports every "
        "detection and, separately, those above a 0.3 confidence threshold; the concentration is derived "
        "from the detection count.",
    "decisions": [
        "Free tier only: the project runs on the Firebase Spark plan with Authentication and Firestore, no "
        "Cloud Functions or Cloud Storage, and the AI server targets a free Docker host, so no credit card "
        "is needed anywhere in the stack.",
        "Stateless AI server: every photo is read in memory, turned into numbers and discarded. The server "
        "has no database access and no user accounts; a shared X-API-Key header only guards the public "
        "endpoint against random traffic.",
        "Owner-only and append-only records: Firestore rules [6] let only the signed-in owner read or write "
        "a path, require a verified email to create a result, and deny updates and deletes on assessments "
        "and history, so a screening record can never be altered after the fact.",
        "Skipped viscosity is stored as null, not zero: the classifier receives a neutral placeholder of 50 "
        "when the step is skipped, but History and the report show Not recorded rather than a false reading.",
        "OpenStreetMap instead of a paid maps API: Overpass [10] and Nominatim need no key or billing. The "
        "trade-off is a 15 km search with an Expand to 30 km option, a five-minute cache and two automatic "
        "retries when the public server is busy.",
        "Environment guard: debug and profile builds refuse the production Firebase project, and debug builds "
        "can route to the local Emulator Suite [12], so testing never writes to real user data.",
    ],

    # --------------------------------------------------------- V. schema
    "schema_intro":
        "The ZMEN data schema is organized around Cloud Firestore [5] documents that all live under the "
        "signed-in user. The users collection holds one profile document per account, keyed by the Firebase "
        "Authentication UID, with the uid, email, display name and timestamps written at sign-up, and the "
        "optional age, address and avatar id (char-01 to char-12) added from Edit Profile; clearing the "
        "avatar deletes the field. Two subcollections belong to each profile. pro_assessments stores the full "
        "record of one ZMEN PRO test: the classification result, the three measured values, how many values "
        "fell below their WHO reference and which ones, and a scoring version. history stores the timeline "
        "entry for the same test, carrying the same three values plus the result badge and a sourceId that "
        "points back to its assessment so a card can be reopened as a full report. Both documents are "
        "written in one atomic batch, so a test is never saved half-way, and History reads the twenty most "
        "recent entries. Photos are never stored; Firebase Storage is not used. Access rules follow "
        "Firestore Security Rules [6].",
    "schema_text":
        "The Cloud Firestore collections and their relationships. Firebase Authentication identifies the "
        "user whose UID names the users document. Each user owns a pro_assessments subcollection and a "
        "history subcollection; each history entry links to exactly one assessment through sourceId. "
        "Viscosity is null when the user skipped the step.",

    # ---------------------------------------------------------- VI. setup
    "setup": {
        "requirements":
            "Flutter 3.x stable with Dart 3.12 or later; Git; VS Code or Android Studio; Android SDK and a "
            "JDK 17 for the app build; Python 3.11 for the AI server, since TensorFlow 2.18 has no newer "
            "wheels; Node.js 18 or later with the Firebase CLI; Java 21 only for the Firebase Emulator Suite; "
            "a Firebase project on the Spark plan with Email/Password Authentication and Cloud Firestore "
            "enabled. Verify with flutter doctor -v and flutter devices.",
        "install": ["git clone <repo-url>", "cd zmen/apps/mobile", "flutter pub get"],
        "firebase_text":
            "android/app/google-services.json is not committed; each teammate generates it for the team's "
            "development project (zmen-live). To use another project:",
        "firebase_cmds": [
            "npm install -g firebase-tools",
            "firebase login",
            "dart pub global activate flutterfire_cli",
            "flutterfire configure --project=<your-project-id>",
            "    --platforms=android",
        ],
        "firebase_text2":
            "In the Firebase Console: enable Email/Password sign-in, register the Android package "
            "health.zmen.zmen_mobile, create a Cloud Firestore database, then deploy the rules from the "
            "firebase folder:",
        "firebase_deploy": "firebase deploy --only firestore:rules,firestore:indexes",
        "server_heading": "AI Server Setup",
        "server_text":
            "From services/ai-server: create a Python 3.11 virtual environment, run pip install -r "
            "requirements.txt, copy .env.example to .env and set API_KEY to a long random string, then run "
            "python main.py. The models sperm_detect_version1.tflite and random_forest_huawei.onnx must be in "
            "models/. Check http://127.0.0.1:8000/health for status ok with both models ready. For a phone on "
            "another network set ENABLE_NGROK=true with an ngrok token, or deploy the Dockerfile to a free "
            "Hugging Face Space. The same key and URL are compiled into the app as AI_SERVER_API_KEY and "
            "AI_SERVER_URL.",
        "run": [
            "flutter run --dart-define=AI_SERVER_URL=http://10.0.2.2:8000 --dart-define=AI_SERVER_API_KEY=<key>",
            "flutter build apk --profile --dart-define-from-file=config/phone-real.json",
        ],
        "first_use": [
            "Open the app, sign up with email and password, open the verification link, then from Home tap",
            "Test Now, tick the checklist, capture the pH strip and sample photos, set or skip viscosity, "
            "view the report, and check History and Care.",
        ],
        "testing": [
            "Run flutter analyze and flutter test in apps/mobile, python -m pytest in services/ai-server, and",
            "npm test in firebase against the Local Emulator Suite [12], so no live Firebase or phone is needed.",
        ],
        "security":
            "Owner-only rules protect users/{uid} and its subcollections; the AI server keeps no photos and "
            "the app has no storage path for them; never commit google-services.json, .env or the API key; "
            "debug and profile builds refuse the production project, so the profile APK is built from a copy "
            "of config/phone-real.example.json that points at the development project; the models are "
            "screening aids that are not clinically validated and the pH thresholds are uncalibrated; "
            "Android is the only supported platform; a free AI host sleeps when idle, so the first scan may "
            "take up to a minute; Buy Testing Kit is a coming-soon placeholder.",
        "completion":
            "For the completion criteria, the application launches successfully, Firebase authentication [4] "
            "and database access [5] work correctly, the core features pass the test cases in the companion "
            "ZMEN Test Cases document, and the platform-specific limitations listed above are documented.",
    },

    # ----------------------------------------------------- screenshots
    "screenshots": [
        "login.png", "signup.png", "verify_email.png", "home_populated.png",
        "start_test.png", "ph_test.png", "semen_test.png", "viscosity.png",
        "result_normal.png", "result_bph.png", "history.png", "maps.png",
        "account.png", "edit_profile.png", "help.png", "privacy_terms.png",
    ],
    "screenshots_text":
        "This section presents screenshots of the finished ZMEN application, captured from the running build "
        "to show how the low-fidelity wireframes in Section III were realized. Each screenshot corresponds to "
        "a wireframe screen and shows the implemented layout, typography and live data, including the trend "
        "charts, a Normal and a BPH Flagged report, the history timeline and the facility map. Together they "
        "document the final user interface and demonstrate that the main features work: authentication and "
        "email verification, the guided three-phase test, results and history, facility search and profile "
        "management.",

    # ------------------------------------------------------ references
    "references": [
        "[1] World Health Organization, \"1 in 6 people globally affected by infertility: WHO,\" Apr. 4, 2023. "
        "[Online]. Available: https://www.who.int/news/item/04-04-2023-1-in-6-people-globally-affected-by-infertility "
        "(accessed Oct. 28, 2026).",
        "[2] World Health Organization, WHO Laboratory Manual for the Examination and Processing of Human Semen, "
        "6th ed. Geneva, Switzerland: WHO, 2021. [Online]. Available: "
        "https://www.who.int/publications/i/item/9789240030787 (accessed Oct. 28, 2026).",
        "[3] Flutter, \"Flutter documentation,\" docs.flutter.dev. [Online]. Available: https://docs.flutter.dev/ "
        "(accessed Oct. 28, 2026).",
        "[4] Google, \"Firebase Authentication,\" Firebase Documentation. [Online]. Available: "
        "https://firebase.google.com/docs/auth (accessed Oct. 28, 2026).",
        "[5] Google, \"Cloud Firestore,\" Firebase Documentation. [Online]. Available: "
        "https://firebase.google.com/docs/firestore (accessed Oct. 28, 2026).",
        "[6] Google, \"Get started with Cloud Firestore Security Rules,\" Firebase Documentation. [Online]. "
        "Available: https://firebase.google.com/docs/firestore/security/get-started (accessed Oct. 28, 2026).",
        "[7] S. Ramírez, \"FastAPI,\" fastapi.tiangolo.com. [Online]. Available: https://fastapi.tiangolo.com/ "
        "(accessed Oct. 28, 2026).",
        "[8] Google, \"LiteRT (TensorFlow Lite) overview,\" Google AI for Developers. [Online]. Available: "
        "https://ai.google.dev/edge/litert (accessed Oct. 28, 2026).",
        "[9] Microsoft, \"ONNX Runtime,\" onnxruntime.ai. [Online]. Available: https://onnxruntime.ai/ "
        "(accessed Oct. 28, 2026).",
        "[10] OpenStreetMap contributors, \"Overpass API,\" OpenStreetMap Wiki. [Online]. Available: "
        "https://wiki.openstreetmap.org/wiki/Overpass_API (accessed Oct. 28, 2026).",
        "[11] J. Nielsen, \"10 usability heuristics for user interface design,\" Nielsen Norman Group, Apr. 24, "
        "1994; last reviewed Jan. 30, 2024. [Online]. Available: "
        "https://www.nngroup.com/articles/ten-usability-heuristics/ (accessed Oct. 28, 2026).",
        "[12] Google, \"Introduction to Firebase Local Emulator Suite,\" Firebase Documentation. [Online]. "
        "Available: https://firebase.google.com/docs/emulator-suite (accessed Oct. 28, 2026).",
    ],
}

# ------------------------------------------------------------ test cases
# Kept in Kevin's register: short scenario, short expected result, one row per behaviour.
_P = "PASS"
TESTS = {
    "title": "ZMEN: AT-HOME MALE FERTILITY AND PROSTATE SCREENING APP – TEST CASES",
    "intro":
        "The following 40 itemized test cases cover the UI and functional behavior of ZMEN together with its "
        "Firebase authentication and database integration and the AI server calls. Each test case lists its "
        "ID, module, test scenario, expected result, the outcome captured on the device, and its status.",
    "cases": [
        ("TC_AUTH_01", "Authentication", "Enter valid email and password on Login, tap Log In",
         "User signs in and reaches the Home shell", _P),
        ("TC_AUTH_02", "Authentication", "Submit Login with an empty or invalid email",
         "Firebase error notice shows; user stays on Login", _P),
        ("TC_AUTH_03", "Authentication", "Enter a wrong password and tap Log In",
         "Wrong-password notice shows; user stays on Login", _P),
        ("TC_AUTH_04", "Authentication", "Sign up with a password shorter than 6 characters",
         "Error: Password must be at least 6 characters", _P),
        ("TC_AUTH_05", "Authentication", "Sign up with non-matching password and confirm password",
         "Error: Passwords do not match", _P),
        ("TC_AUTH_06", "Authentication", "Sign up with valid details",
         "Account and profile created; Verify Email screen shown", _P),
        ("TC_AUTH_07", "Authentication", "Open the verification link, then return to the app",
         "Verify Email detects it and opens Home on its own", _P),
        ("TC_AUTH_08", "Authentication", "Tap Resend email on Verify Email",
         "Verification email sent confirmation shows", _P),
        ("TC_AUTH_09", "Authentication", "Tap Open my email app",
         "Email app opens, or a no-email-app notice shows", _P),
        ("TC_AUTH_10", "Session", "Close and reopen the app while signed in",
         "Home opens without logging in again", _P),
        ("TC_AUTH_11", "Session", "Tap Log Out from Account Settings",
         "Returns to Login; Home is not reachable", _P),
        ("TC_NAV_01", "Navigation", "Tap each tab, then press Back on a non-Home tab",
         "Tabs keep their state; Back returns to Home", _P),
        ("TC_HOME_01", "Home", "Launch Home signed in with saved tests",
         "Greeting, week strip, Last Check and trend cards display", _P),
        ("TC_HOME_02", "Home", "Launch Home with no saved tests",
         "No tests yet message with a Test Now button", _P),
        ("TC_HOME_03", "Home", "Launch Home with exactly one saved test",
         "Trend card shows the first-result note instead of a chart", _P),
        ("TC_HOME_04", "Home", "Tap Buy Testing Kit",
         "Tile is disabled and labeled Coming soon", _P),
        ("TC_TEST_01", "Test Flow", "Tap I'm Ready to Start before ticking the checkbox",
         "Button stays disabled until the box is ticked", _P),
        ("TC_TEST_02", "Test Flow", "Pick a clear pH strip photo and continue",
         "pH value returned; Phase 2 opens", _P),
        ("TC_TEST_03", "Test Flow", "Submit a photo with no readable strip",
         "Could not read a pH value notice; stays in Phase 1", _P),
        ("TC_TEST_04", "Test Flow", "Tap Retake Photo after a capture",
         "Picker reopens; new photo replaces the preview", _P),
        ("TC_TEST_05", "Test Flow", "Submit the microscope photo in Phase 2",
         "Concentration in M/mL returned; Viscosity phase opens", _P),
        ("TC_TEST_06", "Test Flow", "Move the viscosity slider and tap Finish Test",
         "Result classified, saved, and View Results enabled", _P),
        ("TC_TEST_07", "Test Flow", "Tap Skip This Step on Viscosity",
         "Report and History show Viscosity as Not recorded", _P),
        ("TC_TEST_08", "Test Flow", "Tap the X during a phase",
         "Exit the test? confirmation appears", _P),
        ("TC_RES_01", "Report", "Open a Normal result with pH 7.2 and 61 M/mL",
         "Normal Screening Result; both biomarkers marked Normal", _P),
        ("TC_RES_02", "Report", "Open a BPH result with pH 6.8 and 12 M/mL",
         "BPH Flagged; pH and concentration marked Low", _P),
        ("TC_RES_03", "Report", "Tap Find Nearby Urologists & Clinics on a BPH report",
         "Care tab opens with the Urology chip selected", _P),
        ("TC_HIS_01", "History", "Open History after several tests",
         "Entries grouped by day, newest first, with badges", _P),
        ("TC_HIS_02", "History", "Tap View report on an entry",
         "Saved assessment opens with its original date", _P),
        ("TC_HIS_03", "History", "Finish a new test and return to History",
         "Exactly one new entry appears", _P),
        ("TC_CARE_01", "Care", "Tap Allow location on the Care tab",
         "Map centers on the user; Nearby Centers list fills", _P),
        ("TC_CARE_02", "Care", "Tap the Urology chip",
         "Markers and list narrow to urology facilities", _P),
        ("TC_CARE_03", "Care", "Deny location and tap Browse the map instead",
         "Map opens on Metro Manila with Search this area", _P),
        ("TC_CARE_04", "Care", "Tap Directions on a facility card",
         "Maps app opens at the facility location", _P),
        ("TC_PRO_01", "Profile", "Save Edit Profile with an empty username or age 121",
         "Validation error shown; changes not saved", _P),
        ("TC_PRO_02", "Profile", "Choose an avatar and tap Save Changes",
         "Avatar updates on Home and Account Settings", _P),
        ("TC_PRO_03", "Profile", "Open Help & Testing Guide and tap a topic",
         "Topic expands to numbered text steps", _P),
        ("TC_DB_01", "Database", "Finish a test, then inspect Firestore",
         "Assessment and history saved under the user's own UID", _P),
        ("TC_DB_02", "Database", "Read another user's path with a second account",
         "Firestore denies the read", _P),
        ("TC_DB_03", "Database", "Update or delete a saved assessment",
         "Firestore denies the write; record stays immutable", _P),
    ],
    "outro":
        "Test cases serve as structured, step-by-step documentation designed to verify that specific features, "
        "user flows and system functions within the ZMEN application operate correctly and meet all "
        "requirements. Each test case outlines a defined scenario, covering critical modules such as "
        "authentication and email verification, navigation, the Home dashboard, the three-phase test flow, "
        "the analysis report, history, facility search, profile settings and database security, together with "
        "the precise expected result. By running these test cases systematically, the developers can validate "
        "application stability, confirm accurate synchronization with Cloud Firestore [2], catch validation "
        "errors and edge cases early, and check that owner-only, append-only access rules [3] hold. Together "
        "with the automated flutter test, pytest and Firebase rules suites run against the Local Emulator "
        "Suite [4], they support a consistent user experience across all screens.",
    "references": [
        "[1] Google, \"Firebase Authentication,\" Firebase Documentation. [Online]. Available: "
        "https://firebase.google.com/docs/auth (accessed Oct. 28, 2026).",
        "[2] Google, \"Cloud Firestore,\" Firebase Documentation. [Online]. Available: "
        "https://firebase.google.com/docs/firestore (accessed Oct. 28, 2026).",
        "[3] Google, \"Get started with Cloud Firestore Security Rules,\" Firebase Documentation. [Online]. "
        "Available: https://firebase.google.com/docs/firestore/security/get-started (accessed Oct. 28, 2026).",
        "[4] Google, \"Introduction to Firebase Local Emulator Suite,\" Firebase Documentation. [Online]. "
        "Available: https://firebase.google.com/docs/emulator-suite (accessed Oct. 28, 2026).",
        "[5] World Health Organization, WHO Laboratory Manual for the Examination and Processing of Human Semen, "
        "6th ed. Geneva, Switzerland: WHO, 2021. [Online]. Available: "
        "https://www.who.int/publications/i/item/9789240030787 (accessed Oct. 28, 2026).",
    ],
}
