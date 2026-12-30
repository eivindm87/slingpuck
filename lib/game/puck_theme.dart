import 'dart:ui';

import 'package:sling_puck/models/puck_state.dart';

const iceColor = Color(0xff5bd4ef);
const fireColor = Color(0xffff674b);

Color puckColor(Team team) => team == Team.teal ? iceColor : fireColor;

String puckElementName(Team team) => team == Team.teal ? 'ICE' : 'FIRE';
