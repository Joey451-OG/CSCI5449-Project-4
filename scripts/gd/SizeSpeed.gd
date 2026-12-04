class_name SizeSpeed
## "Big" theme: smaller things move quickly, larger things move slowly.
## Used by Player, BaseEnemy (walk speed) and Bazooka (rocket flight time).

## How strongly size changes speed. Speed is multiplied by size ^ -SIZE_SPEED_EXPONENT:
## 0 = size doesn't matter, 1 = half the size moves twice as fast.
const SIZE_SPEED_EXPONENT := 1


## Speed multiplier for something at the given size (1.0 = normal size and speed).
static func speed_scale(size: float) -> float:
	return pow(maxf(size, 0.01), -SIZE_SPEED_EXPONENT)
