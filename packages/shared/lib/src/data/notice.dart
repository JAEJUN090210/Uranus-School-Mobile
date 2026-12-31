import 'week.dart';

/// 공지를 볼 학년이나 반. number가 null이면 그 학년 전체이다.
typedef Target = ({int grade, int? number});

class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.body,
    required this.author,
    required this.mine,
    required this.wholeSchool,
    required this.targets,
    required this.pinned,
    required this.createdAt,
    required this.editedAt,
  });

  Notice.fromJson(Json json)
    : id = json['id'] as String,
      title = json['title'] as String,
      body = json['body'] as String,
      author = json['author'] as String?,
      mine = json['mine'] as bool,
      wholeSchool = json['wholeSchool'] as bool,
      targets = [
        for (final target in json['targets'] as List)
          (
            grade: (target as Json)['grade'] as int,
            number: target['number'] as int?,
          ),
      ],
      pinned = json['pinned'] as bool,
      createdAt = json['createdAt'] as String,
      editedAt = json['editedAt'] as String?;

  final String id;
  final String title;
  final String body;

  /// 학생에게 이름을 숨기는 학교면 null이다.
  final String? author;
  final bool mine;
  final bool wholeSchool;
  final List<Target> targets;
  final bool pinned;
  final String createdAt;

  /// 고친 적이 없으면 null이다.
  final String? editedAt;

  /// 마지막으로 바뀐 때. 고치면 다시 읽지 않은 것이 된다.
  String get stamp => editedAt ?? createdAt;

  /// "학교 전체", "1학년, 2-3"
  String get targetLabel => wholeSchool
      ? '학교 전체'
      : targets
            .map(
              (target) => target.number == null
                  ? '${target.grade}학년'
                  : '${target.grade}-${target.number}',
            )
            .join(', ');
}

final _link = RegExp(r'https?://[!-~]*[\w/=&#%+-]');

/// 글에서 주소를 찾아 나눈다. 주소 바로 뒤에 붙은 한글과 문장 부호는 주소로 보지 않는다.
List<({String text, bool isLink})> splitLinks(String text) {
  final parts = <({String text, bool isLink})>[];
  text.splitMapJoin(
    _link,
    onMatch: (match) {
      parts.add((text: match[0]!, isLink: true));
      return '';
    },
    onNonMatch: (rest) {
      if (rest.isNotEmpty) parts.add((text: rest, isLink: false));
      return '';
    },
  );
  return parts;
}
