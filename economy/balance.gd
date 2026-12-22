extends RefCounted

const TradeBase = preload("res://gameplay/trade_base_layout.gd")

const CAPACITY := 8
const CUP_PRICE := 24
const CUP_SIP := 3
const SIP_INTERVAL_MS := 500
const BOOTH_TIME := 2.0
const BOOTH_RADIUS := 1.0
const SHOP_RADIUS := 1.25
const BOOTHS := [Vector2(-3, 2), Vector2(3, 2)]
const SHOP := Vector2(0, 2)
const PUMP_SITE := Vector2(-4, -1)
const PUMP_PRICE := 48
const PUMP_RATE := 2
const BUCKET_PRICE := 16
const BUCKET_CAPACITY := 6
const DRAIN_INLET := Vector2(4.8, -1.5)

# Legacy tank constants retain half-litre units. Live trade water uses mL in TradeRules.
const TRADE_TANK := TradeBase.TANK
const TRADE_REGISTER := TradeBase.REGISTER
const TRADE_SHOP := TradeBase.WORKSHOP
const TRADE_INTERACT_RADIUS := 1.15
const TRADE_TANK_CAPACITIES := [24, 48, 96, 192, 384, 512, 768, 1024, 1536, 2048]
const TRADE_TANK_PRICES := [24, 48, 96, 192, 240, 300, 370, 450, 560]
