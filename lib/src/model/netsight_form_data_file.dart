/// Definition of data holder of form data file.
class NetSightFormDataFile {
  const NetSightFormDataFile(
    this.fileName,
    this.contentType,
    this.length, {
    this.fieldName,
  });

  final String? fileName;
  final String contentType;
  final int length;

  /// Name of the multipart field the file was sent under, when known.
  final String? fieldName;
}
