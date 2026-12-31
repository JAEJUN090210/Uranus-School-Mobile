import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _notices = {
  'SEED Design': ['SEED-NOTICE.txt', 'SEED-LICENSE.txt'],
  'Pretendard': ['Pretendard-NOTICE.txt'],
};

/// 디자인과 글꼴의 라이선스를 앱의 라이선스 목록에 넣는다.
void registerLicenses() => LicenseRegistry.addLicense(() async* {
  for (final MapEntry(key: name, value: files) in _notices.entries) {
    for (final file in files) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('packages/shared/licenses/$file'));
    }
  }
});
