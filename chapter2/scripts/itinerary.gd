extends RefCounted
## Director and QA share a route, never a separate implementation of a puzzle.
## Waypoints are targets for the same velocity controller that WASD drives.
const L=preload("res://scripts/landmarks.gd")
const TURN_2:=Vector3(-.85,10.80,-36.37)
const TURN_3:=Vector3(3.40,14.00,-36.37)
const EAST_LANDING:=Vector3(4.71,14.0,-36.38)
const NORTH:=Vector3(3.51,14.,-40.63)
const TURN_4:=Vector3(-1.02,17.20,-40.63)
const THRESHOLD:=Vector3(-1.03,17.2,-34.90)
const PORCH:=Vector3(1.35,18.20,-34.90)
const WELL:=Vector3(1.35,18.20,-36.93)
const TOP:=Vector3(1.35,20.80,-40.35)
const NE:=Vector3(3.24,20.80,-40.31)
const PULL:=Vector3(3.12,20.80,-38.25)
const NW:=Vector3(.02,20.8,-40.28)
const LAMP:=Vector3(-.88,10.80,-36.88)
const PORCH_2:=Vector3(-.85,10.80,-34.89)
const HOME:=Vector3(10.12,7.6,-33.48)
const BY_FIRE:=Vector3(10.96,7.66,-38.95)
const BY_BOOK:=Vector3(14.08,7.66,-39.84)
const BY_POT:=Vector3(13.30,7.66,-35.58)
const BY_DESK:=Vector3(12.07,7.66,-39.57)
const ART:=Vector3(3.10,10.80,-39.97)
const ARCH:=Vector3(4.22,10.80,-39.29)
const WINDOW:=Vector3(8.27,10.65,-38.56)
const LOW:=Vector3(7.32,15.21,-84.31)
const HIGH:=Vector3(9.14,16.05,-83.48)
const LOW_STEP:=Vector3(6.89,15.21,-83.15)
const BRIDGE:=Vector3(5.26,15.27,-85.65)
const STAIR_ROUTE:=[TURN_2,TURN_3,EAST_LANDING,Vector3(4.69,14,-39.22)]
const ASCENT:=[Vector3(4.65,14.,-40.62),NORTH,TURN_4,Vector3(-1.07,17.20,-38.82),Vector3(-1.07,17.20,-36.4),THRESHOLD,PORCH,WELL,TOP]
const DESCENT:=[TOP,WELL,PORCH,THRESHOLD,Vector3(-1.07,17.2,-36.43),Vector3(-1.07,17.2,-38.82),TURN_4,NORTH,Vector3(4.66,14,-40.62),EAST_LANDING,TURN_3,TURN_2,Vector3(-.87,10.80,-34.9),Vector3(4.20,7.60,-34.89)]
const BACK:=[Vector3(6.04,11.2,-68.23),Vector3(6.04,11.2,-70.86),L.BACK_GATE,Vector3(6.04,11.2,-74.5),Vector3(6.04,15.15,-82.31),L.NEAR]
const TOWN:=[Vector3(-1.19,2.6,13.),Vector3(-1.95,2.60,11.),Vector3(-4.82,2.6,9.53),Vector3(-8.93,2.6,8.16),Vector3(-12.86,2.6,7.75),Vector3(-14.97,2.60,7.19),Vector3(-14.97,5.10,-.84),Vector3(-14.07,5.1,-4.04),Vector3(-10.92,5.10,-4.40),Vector3(-5.10,5.10,-3.23),Vector3(-2.69,5.10,-2.83)]
const PLAZA:=[Vector3(-3.2,5.1,-8.38),Vector3(-6.87,5.1,-12.75),Vector3(-9.96,5.1,-15.09),Vector3(-12.46,5.1,-16.58),Vector3(-12.46,7.60,-26.34),Vector3(-9.28,7.60,-28.73),Vector3(.12,7.60,-29.2)]
const TO_HALL:=[Vector3(-.827,7.60,-33.4),Vector3(-.827,7.60,-36.72),L.HALL]
const TO_HOME:=[Vector3(-.811,7.6,-33.16),Vector3(5.36,7.6,-32.75),Vector3(9.93,7.6,-32.62),HOME]
const COTTAGE:=[Vector3(10.21,7.65,-34.93),Vector3(10.55,7.65,-36.08),Vector3(11.63,7.65,-38.76),Vector3(12.05,7.65,-39.95)]
const WEST:=[Vector3(10.01,10.60,-38.45),Vector3(9.44,10.6,-38.53),WINDOW]
const AROUND:=[Vector3(3.15,10.8,-39.29),Vector3(3.19,10.8,-40.32),Vector3(2.08,10.8,-40.34),Vector3(-.95,10.8,-40.55),Vector3(-.95,10.8,-38.72),Vector3(-.95,10.8,-37.42)]
const TO_YARD:=[Vector3(4.29,7.60,-33.89),Vector3(6.35,7.60,-33.9),L.STEPS,Vector3(6.35,10.2,-48.16),Vector3(3.25,10.2,-49.06)]
const TO_MARK:=[Vector3(.08,10.2,-48.75),Vector3(-5.39,10.2,-48.78),Vector3(-6.51,10.2,-50.84)]
const SCHOOL:=[Vector3(-8.21,10.20,-52.44),Vector3(-8.21,11.20,-55.97),Vector3(-8.21,11.20,-56.66)]
const CLASSROOM:=[Vector3(-8.21,11.235,-58.59),Vector3(-7.72,11.235,-59.76),Vector3(-6.91,11.235,-60.55)]
const CORRIDOR:=[Vector3(-8.19,11.23,-60.58),Vector3(-8.19,11.23,-62.54),Vector3(-4.53,11.23,-62.54),Vector3(-4.53,11.23,-65.19),Vector3(-4.22,11.23,-66.71),Vector3(-1.77,11.23,-66.75),Vector3(.63,11.23,-64.89),Vector3(1.37,11.23,-64.89)]
const EAST_DOOR:=[Vector3(3.04,11.20,-64.89),Vector3(5.76,11.2,-65.11)]
const HARVEST:=[Vector3(3.42,15.21,-83.22),Vector3(2.41,15.21,-83.69)]
const CROSS:=[BRIDGE,Vector3(5.26,15.30,-88.7),Vector3(5.26,15.27,-90.95),Vector3(5.28,15.27,-92.13),Vector3(5.98,15.23,-93.34)]

static func spawn(beat: int) -> Vector3:
	return [L.GATE,PLAZA[-1],HOME,ARCH,LAMP, PULL,TO_MARK[-1],L.NEAR,L.NEAR][beat-1]+Vector3.UP*.026
