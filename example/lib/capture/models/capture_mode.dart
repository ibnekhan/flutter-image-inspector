/// What the guided camera is capturing.
enum CaptureMode {
  /// A product photo — centering guide, no text gates.
  product,

  /// The ingredient label — full text gates + auto-capture.
  ingredients,
}
