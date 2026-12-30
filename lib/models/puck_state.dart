import 'dart:math';

enum Team { coral, teal }

class PuckState {
  PuckState({
    required this.id,
    required this.team,
    required this.seat,
    required this.x,
    required this.y,
    this.vx = 0,
    this.vy = 0,
    this.radius = 18,
    this.active = true,
  });

  factory PuckState.fromJson(Map<String, dynamic> json) => PuckState(
        id: json['id'] as String,
        team: json['team'] == 'teal' ? Team.teal : Team.coral,
        seat: (json['seat'] as num).toInt(),
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        vx: (json['vx'] as num?)?.toDouble() ?? 0,
        vy: (json['vy'] as num?)?.toDouble() ?? 0,
        radius: (json['radius'] as num?)?.toDouble() ?? 18,
        active: json['active'] as bool? ?? true,
      );

  final String id;
  final Team team;
  final int seat;
  double x;
  double y;
  double vx;
  double vy;
  final double radius;
  bool active;

  double get speed => sqrt(vx * vx + vy * vy);

  Map<String, dynamic> toJson() => {
        'id': id,
        'team': team.name,
        'seat': seat,
        'x': x,
        'y': y,
        'vx': vx,
        'vy': vy,
        'radius': radius,
        'active': active,
      };

  PuckState copy() => PuckState.fromJson(toJson());
}

class MatchImpact {
  MatchImpact({
    required this.version,
    required this.index,
    required this.x,
    required this.y,
    required this.speed,
    required Set<Team> elements,
  }) : elements = Set.unmodifiable(elements);

  factory MatchImpact.fromJson(Map<String, dynamic> json) => MatchImpact(
    version: (json['version'] as num).toInt(),
    index: (json['index'] as num).toInt(),
    x: (json['x'] as num).toDouble(),
    y: (json['y'] as num).toDouble(),
    speed: (json['speed'] as num).toDouble(),
    elements: (json['elements'] as List<dynamic>)
        .map((value) => Team.values.byName(value as String))
        .toSet(),
  );

  final int version;
  final int index;
  final double x;
  final double y;
  final double speed;
  final Set<Team> elements;

  String get id => '$version:$index';

  Map<String, dynamic> toJson() => {
    'version': version,
    'index': index,
    'x': x,
    'y': y,
    'speed': speed,
    'elements': elements.map((team) => team.name).toList(),
  };
}

class MatchState {
  MatchState({
    required this.pucks,
    Map<Team, int>? scores,
    List<MatchImpact>? impacts,
    this.version = 0,
  }) : scores = scores ?? <Team, int>{Team.coral: 0, Team.teal: 0},
       impacts = impacts ?? [];

  factory MatchState.initial() {
    const columns = <double>[86, 126, 166, 206];
    final top = List<PuckState>.generate(
      columns.length,
      (index) => PuckState(
        id: 'teal-$index',
        team: Team.teal,
        seat: 1,
        x: 360 - columns[index] - 8,
        y: index.isEven ? 74 : 116,
      ),
    );
    final bottom = List<PuckState>.generate(
      columns.length,
      (index) => PuckState(
        id: 'coral-$index',
        team: Team.coral,
        seat: 0,
        x: columns[index] + 8,
        y: index.isEven ? 546 : 504,
      ),
    );
    return MatchState(pucks: [...top, ...bottom]);
  }

  factory MatchState.fromJson(Map<String, dynamic> json) => MatchState(
        pucks: (json['pucks'] as List<dynamic>? ?? const [])
            .map((item) =>
                PuckState.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
        scores: {
          Team.coral:
              (json['scores']?['coral'] as num?)?.toInt() ?? 0,
          Team.teal: (json['scores']?['teal'] as num?)?.toInt() ?? 0,
        },
        impacts: (json['impacts'] as List<dynamic>? ?? const [])
            .map((item) =>
                MatchImpact.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
        version: (json['version'] as num?)?.toInt() ?? 0,
      );

  final List<PuckState> pucks;
  final Map<Team, int> scores;
  final List<MatchImpact> impacts;
  int version;

  Map<String, dynamic> toJson() => {
        'pucks': pucks.map((puck) => puck.toJson()).toList(),
        'scores': {
          'coral': scores[Team.coral],
          'teal': scores[Team.teal],
        },
        'impacts': impacts.map((impact) => impact.toJson()).toList(),
        'version': version,
      };

  MatchState copy() => MatchState(
        pucks: pucks.map((puck) => puck.copy()).toList(),
        scores: {...scores},
        impacts: List.of(impacts),
        version: version,
      );
}
