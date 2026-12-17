class_name PersonView
extends RefCounted
## Read-only snapshot of one person at one clock time, for the view.

var uid: int = 0
var role: String = ""
var state: Person.State = Person.State.OFFSITE
var x: float = 0.0  ## Cell x as a float.
var floor_index: int = 0  ## Floor row the person is drawn on (the lower floor while climbing).
var floor_pos: float = 0.0  ## Floor as a float; fractional while climbing.
var lane: int = 0  ## 0 = nearest the viewer.
var stress: float = 0.0
var tint: StressModel.Tint = StressModel.Tint.CALM
var facing: int = 0  ## -1 left, 0 none, 1 right.
var facility_uid: int = 0  ## Placement the person is using or queuing at (0 = none).
var shaft_uid: int = 0  ## LIFT_WAIT / LIFT_RIDE: the shaft placement (also in facility_uid).
var car_index: int = -1  ## LIFT_RIDE: car inside the shaft, -1 when unknown. floor_pos is the car's floor.
