import 'package:favourites/core/capture/attachment_picker.dart';
import 'package:favourites/core/models/item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('attachment kind is derived from the file extension', () {
    expect(attachmentKindForName('screenshot.PNG'), AttachmentKind.image);
    expect(attachmentKindForName('clip.mov'), AttachmentKind.video);
    expect(attachmentKindForName('voice.ogg'), AttachmentKind.audio);
    expect(attachmentKindForName('spec.pdf'), AttachmentKind.file);
    expect(attachmentKindForName('no-extension'), AttachmentKind.file);
  });
}
