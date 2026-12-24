/// How the engine writes to the console (what went wrong, and the AI's verbose trace): neither the app nor the
/// server hands the engine another place for it.
void engineLog(String message) {
  // ignore: avoid_print
  print(message);
}
