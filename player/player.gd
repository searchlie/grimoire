extends CharacterBody2D

# プレイヤーの状態を定義
enum PLAYER_STATE {
	IDLE,
	RUN,
	JUMP,
	FALL,
}

# 重力の設定
var GRAVITY = ProjectSettings.get_setting("physics/2d/default_gravity")

# アニメーションスプライトの参照
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D

# 移動関連の設定
@export_group("move")
@export var move_speed: float = 140.0  # px/秒（#20: 120〜160 の範囲で調整）

# ジャンプ関連の設定
@export_group("jump")
@export var jump_force: float = -400.0  # ジャンプ力
@export var max_y_velocity: float = 600.0  # 最大Y速度　落下
@export var MIN_JUMP_VELOCITY: float = -150.0  # 最大Y速度

var can_jump: bool = false  # ジャンプ可能かどうかのフラグ
var supress_jump: bool = false  # ジャンプ抑制フラグ

## 足場を離れてからジャンプを受け付ける猶予（秒）
const COYOTE_TIME: float = 0.1
## 着地前に押したジャンプを保持する時間（秒）
const JUMP_BUFFER_TIME: float = 0.1
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0

# プレイヤーの移動と状態管理
var direction: Vector2 = Vector2.ZERO
var state: PLAYER_STATE = PLAYER_STATE.IDLE  # 現在の状態
## 石（ブロック）の中に埋まっているか。true の間は移動・ジャンプ・重力をすべて止める
## 石の中ではアニメーションも止める（idle が動き続けると不自然なため）
var in_wall: bool = false:
	set(value):
		in_wall = value
		if not is_node_ready():
			return
		if value:
			animated_sprite_2d.pause()
		else:
			animated_sprite_2d.play()

## 鍵の取得・鍵扉の開錠を受け付けるか。石の中では受け付けない（仕様書 項目9・16）
## 死亡状態を実装したら、ここに死亡中も加える（項目13）
func can_use_keys() -> bool:
	return not in_wall

## 残りこのフレーム数だけ物理処理を止める。チェックアウト直後、戻した床・シャッターの当たり判定が
## 物理に反映されるまでの間、古い（戻す前の）壁に押し出されて本物の壁にめり込まないようにする
var hold_physics_frames: int = 0

# 物理処理のメインループ
func _physics_process(delta: float) -> void:
	if hold_physics_frames > 0:
		hold_physics_frames -= 1
		velocity = Vector2.ZERO
		return
	if in_wall:
		velocity = Vector2.ZERO
		return
	apply_gravity(delta)  # 重力の適用
	get_input()  # 入力の取得
	apply_movement(delta)  # 移動の適用
	move_and_slide()  # スライドしながら移動
	update_state()  # 状態の更新

# 重力を適用
func apply_gravity(delta: float):
	if !is_on_floor():  # 床に触れていない場合
		velocity.y += GRAVITY * delta
		velocity.y = min(velocity.y, max_y_velocity)

# プレイヤーの入力を取得
func get_input():
	# 左右移動の入力を取得
	direction.x = Input.get_axis("move_left", "move_right")

	# ジャンプの入力処理（#20: コヨーテタイムと先行入力）
	var delta := get_physics_process_delta_time()
	if is_on_floor():
		coyote_timer = COYOTE_TIME
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = JUMP_BUFFER_TIME
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		can_jump = true
		jump_buffer_timer = 0.0
		coyote_timer = 0.0  # 空中での二段ジャンプを防ぐ

	if Input.is_action_just_released("jump") and velocity.y < MIN_JUMP_VELOCITY:
		supress_jump = true

const BLOOD_PARTICLES = preload("res://effects/blood_splash.tscn")

func blood_effect():
	# 2. インスタンス化（生成）する
	var blood = BLOOD_PARTICLES.instantiate()
	
	# 3. メインのステージ（親ノードなど）に追加する
	# ※敵自身（self）の子にすると、敵が動いたときに血飛沫まで一緒に移動してしまうため
	get_parent().add_child(blood)
	
	# 4. 敵の現在位置にエフェクトを配置
	blood.global_position = global_position
	
	blood.process_material.direction = Vector3(0, 1, 0) # ※Vector3である点に注意！
	# 5. パーティクルを発射
	blood.emitting = true
	
	# 6. 再生が終わったら自動でメモリから削除する（これ重要！）
	# Lifetime（生存時間）が過ぎたら queue_free() を呼ぶタイマーを裏で作る
	await get_tree().create_timer(blood.lifetime).timeout
	blood.queue_free()

# プレイヤーの移動処理
func apply_movement(delta: float):
	if can_jump:
		velocity.y = jump_force  # ジャンプ力を適用
		can_jump = false
		# 先行入力で、着地前にボタンを離していたら小ジャンプにする
		if not Input.is_action_pressed("jump"):
			velocity.y = MIN_JUMP_VELOCITY
	elif supress_jump:
		velocity.y = MIN_JUMP_VELOCITY
		supress_jump = false
	elif direction.x:
		# プレイヤーの向きを左右反転
#		animated_sprite_2d.flip_h = direction.x < 0
		# 移動方向に応じて、Pivotごとまるごと左右反転させる
		if direction.x < 0:
			scale.y = -1 # 左向き
			rotation = PI
		else:
			scale.y = 1  # 右向き
			rotation = 0
		velocity.x = direction.x * move_speed  # 横方向の移動速度
	else:
		velocity.x = 0  # 横方向の速度をリセット

# プレイヤーの状態を更新
func update_state():
	if is_on_floor():  # プレイヤーが地面に触れている場合
		if velocity.x == 0:
			set_state(PLAYER_STATE.IDLE)  # 待機状態
		else:
			set_state(PLAYER_STATE.RUN)  # 走行状態
	else:
		if velocity.y > 0:
			set_state(PLAYER_STATE.FALL)  # 落下状態
		else:
			set_state(PLAYER_STATE.JUMP)  # ジャンプ状態

## 操作を止めるとき（会話など）に呼ぶ。速度を 0 にして待機アニメに切り替える
## （走ったまま止めると、その場で走り続けて見えるため）
func stop() -> void:
	velocity = Vector2.ZERO
	if state == PLAYER_STATE.RUN:
		set_state(PLAYER_STATE.IDLE)

# プレイヤーの状態を設定
func set_state(new_state: PLAYER_STATE):
	if new_state == state:  # 状態が変更されていない場合
		return

	state = new_state  # 新しい状態に変更

	match state:  # 状態に応じたアニメーションの再生
		PLAYER_STATE.IDLE:
			animated_sprite_2d.play("idle")
		PLAYER_STATE.RUN:
			animated_sprite_2d.play("run")
		PLAYER_STATE.JUMP:
			animated_sprite_2d.play("jump")
		PLAYER_STATE.FALL:
			animated_sprite_2d.play("fall")
