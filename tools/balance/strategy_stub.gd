class_name StrategyStub
extends BalanceStrategy
## Placeholder for S2 (residential) and S3 (hotel/leisure): reports not_implemented.

var _id: String = "S0"


func _init(p_id: String = "S0") -> void:
	_id = p_id


func id() -> String:
	return _id
