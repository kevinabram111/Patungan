import ModelHarness

// swift run harness check            -> availability and language report
// swift run harness run              -> the 15 sample chats as JSON for score.py
// swift run harness run holdout/chats -> every .txt chat in that folder
let args = Array(CommandLine.arguments.dropFirst())
switch args.first {
case "check":
    print(await availabilityReport())
case "run":
    if args.count > 1 {
        print(await runAllChats(loadChats(folder: args[1])))
    } else {
        print(await runAllChats())
    }
default:
    print("usage: swift run harness check | run [folder]")
}
