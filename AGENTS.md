# AGENTS.md

## 🎮 Game Overview

**Genre:** Auto Battler / 2D Strategy
**Engine:** Godot
**Core Objective:**

- Win **10 rounds** (earn 10 trophies) → **Victory**
- Lose **5 rounds** (lose all lives) → **Defeat**

**Core Mechanic:**
Combat is resolved automatically using **2D physics and rotational collisions**, while the player focuses on **economy, positioning, and team composition**.

---

## 🔁 Core Game Loop

The game alternates between two phases:

1. **Management Phase (Shop)**
2. **Combat Phase (Arena)**

Loop continues until win or loss condition is met.

---

## 🛒 Management Phase (Shop)

### 💰 Economy

- Player gains **10 gold per round**
- Gold persists between rounds

### 🧾 Available Actions

| Action         | Cost | Description                   |
| -------------- | ---- | ----------------------------- |
| Buy Fighter    | 3    | Choose 1 of 5 random fighters |
| Buy Consumable | 2    | Choose 1 of 2 items           |
| Buy XP         | 3    | Gain 1 player XP              |
| Reroll Shop    | 1    | Refresh available options     |
| Position Team  | Free | Arrange units on board        |

---

## 📊 Player Level System

- Player gains **+1 XP per round automatically**

| Level | XP Required | Team Size     |
| ----- | ----------- | ------------- |
| 1     | 0           | Base          |
| 2     | 2           | +1 Slot       |
| 3     | 3           | +1 Slot       |
| 4     | 5           | +1 Slot       |
| 5     | Max         | Max Team Size |

---

## 🧬 Fighter Level System (Merge)

- Dragging identical units merges them
- Each merge grants **+1 XP**

| Level | XP Required | Effect                     |
| ----- | ----------- | -------------------------- |
| 1     | 0           | Base                       |
| 2     | 3           | Significant power increase |

---

## ⚔️ Combat Phase (Arena)

### 👥 Matchmaking

- Async battle vs **ghost teams**
- Same round opponents
- Fallback:
  - Auto-win OR
  - Bot (future)

---

### 🧱 Arena Rules

- **3s freeze** before combat starts
- Fighters launched with **random direction and rotation**
- Walls:
  - Fully elastic (no energy loss)

- Max duration: **60 seconds**
- After timeout → **shrinking arena**

---

### 🤝 Outcomes

| Result | Effect    |
| ------ | --------- |
| Win    | +1 Trophy |
| Loss   | -1 Life   |
| Draw   | No change |

---

## ⚙️ Physics & Collision Rules

### General

- Allies do **not damage each other**
- Projectiles do **not collide with each other**

### Collision Types

| Interaction        | Behavior                      |
| ------------------ | ----------------------------- |
| Fighter vs Fighter | Elastic collision (no damage) |
| Weapon vs Fighter  | Applies damage/effect         |
| Weapon vs Weapon   | Bounce + invert rotation      |

---

## 🧍 Base Fighter Stats

All fighters share:

- Health: 50
- Base Damage: 1
- Same gravity
- Same rotation speed
- Same movement cap

**Scaling is defined by weapon/class**

---

## 🗡️ Fighter Classes / Weapons

### Sword (Melee)

- On hit → +Damage
  - Lv1: +1
  - Lv2: +2

---

### Dagger (Melee)

- On hit → +20% rotation speed (max 400%)
- Damage:
  - Lv1: 1
  - Lv2: 2

---

### Bow (Projectile)

- Fires every 3s
- On hit → +Projectiles per shot
- Damage:
  - Lv1: 1
  - Lv2: 2

- Max projectiles: 100

---

### Shield (Defense)

- Reflects incoming damage
- On hit → grows size
  - Lv1: +2% (max 100%)
  - Lv2: +4% (max 200%)

---

### Runner (Unarmed)

- Damage based on momentum
- On collision:
  - Lv1:
    - Lose 75% speed
    - +10% max speed

  - Lv2:
    - Lose 50% speed
    - +20% max speed

---

## 🔗 Synergies

### Weapon Master

- Condition:
  - 2 different melee weapons

- Effect:
  - +20% base damage

---

## 🧪 Consumables

| Item           | Effect                      |
| -------------- | --------------------------- |
| Apple          | +20 HP (next round only)    |
| Training Sword | +1 Damage (next round only) |
| Heart          | +5 Max HP (permanent)       |

---

## 🧭 Agent Responsibilities

### 🎯 Game Logic Agent

Responsible for:

- Validating combat rules
- Enforcing economy rules
- Applying synergies and buffs

---

### ⚙️ Physics Agent

Responsible for:

- Collision handling
- Rotation and velocity logic
- Arena constraints

---

### 🧠 AI / Matchmaking Agent

Responsible for:

- Ghost team selection
- Fallback logic
- Difficulty balancing (future)

---

### 🛒 Shop Agent

Responsible for:

- RNG generation (fighters/items)
- Reroll logic
- Cost validation

---

### 🧩 Balance Agent

Responsible for:

- Scaling values
- Weapon tuning
- Meta analysis (future)

---

## 🚀 Roadmap (Future Features)

- Fighter rarity system
- Map variations (obstacles)
- Interest-based economy
- Cloud database for matchmaking

---

## ⚠️ Constraints

- Combat must remain **fully deterministic after start**
- Physics must be **stable and reproducible**
- No manual input during combat phase
- All buffs reset unless explicitly permanent

---

## 🧪 Testing Guidelines

Agents should validate:

- Economy correctness (gold flow)
- Merge logic consistency
- Collision outcomes
- Scaling limits (caps respected)
- Round transitions
- Win/Loss conditions

---

## 📌 Notes for Agents

- Prefer **data-driven design**
- Avoid hardcoding values
- Keep systems modular
- Ensure reproducibility for ghost battles

---
