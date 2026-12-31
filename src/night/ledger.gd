class_name Ledger
extends RefCounted
## The cash drawer. Whole dollars, no cents.

var cash: int = 0
var room_price: int = 48
var rent: int = 144
## Every line of the night, for the 6 AM count: [text, amount].
var lines: Array[Array] = []


func _init(start_cash: int = 0, tonight_rent: int = 144, price: int = 48) -> void:
	cash = start_cash
	rent = tonight_rent
	room_price = price


func earn(amount: int, what: String) -> void:
	cash += amount
	lines.append([what, amount])


func short_by() -> int:
	return maxi(rent - cash, 0)


## True if the rent was paid. A short drawer keeps its cash and costs the job.
func pay_rent() -> bool:
	if cash < rent:
		return false
	cash -= rent
	lines.append(["Rent", -rent])
	return true
