# Patungan core package

Everything in the app except the SwiftUI views, as a Swift package so it can be tested with `swift test` on the Mac:
the domain logic, the readers (dummy, rule-based, backend), the network layer and the ViewModel.
The folders mirror `ios/ai-project-ios/`, and the package uses the app's concurrency settings
(MainActor by default, approachable concurrency, member import visibility), so `swift test` catches what Xcode would.
Until the app has a test target, keep both copies in step.

```
Patungan/
├─ App/                  AppDependencies (builds the reader chain for the reader toggle)
├─ Domain/Models/        ChatLine, ChatReading, OrderItem, FeeSettings, Bill (+ LineStatus, BillIssue), SplitResult, ReadSource
├─ Domain/Services/      ChatPreprocessor, RupiahParser, FeeParser, OrderResolver (v3 rules), SplitCalculator, BillMerger, BillChecker, SummaryFormatter
├─ Data/Reading/         ChatReader, RemoteChatReader, MockChatReader, RuleBasedChatReader, FallbackChatReader, LineReadingCache
│  └─ Dummy/             SampleChats (the 15 test chats), RecordedReadings (Sahabat-AI's real answers for them)
├─ Data/Network/         APIClient, Endpoints, APIError, DTOs
├─ Data/Config/          BackendConfig, ReaderSettings (dummy or backend, and the dummy scenario)
├─ Features/BillSplit/ViewModels/   BillSplitViewModel
└─ Shared/Formatting/    RupiahFormatter
PatunganTests/
├─ Domain/               the 15 sample chats end to end, split rules, parsers, merging
├─ Data/                 reader chain, cache, rule-based reader, RemoteChatReader, backend contract
├─ Features/             BillSplitViewModel: every read state, cancelling, edits surviving a re-read
├─ Support/              StubServer.swift
└─ Fixtures/             SampleExpectations.swift, Contract/ (copied from backend/contract)
```

## Run the tests

```bash
cd ios-tests
swift test
```

No backend or model needed.

## The reader toggle

The app's toolbar has a Reader menu:
- **Dummy data** (the default): `MockChatReader` replays what Sahabat-AI actually returned for the sample chats, and reads any other line with the rule-based parser. Its scenarios are Normal, Slow (4 s), Mac offline (falls back to the rules) and Every reader fails.
- **Mac backend**: `RemoteChatReader` through patungan-backend, falling back to the rules when the Mac can't be reached.

## Backend on a real iPhone

The app's `Info.plist` (next to the Xcode project) already allows local networking and has the Local Network usage text.
For a real iPhone, set the Mac's address in an xcconfig (the `$()` stops `//` being read as a comment):

```
BACKEND_URL = http:/$()/192.168.1.20:8000
BACKEND_API_TOKEN = same-as-API_TOKEN-in-.env
```

With no `BACKEND_URL`, the app uses `http://127.0.0.1:8000`, which is right for the simulator.
