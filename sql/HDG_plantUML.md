### 5.1.B - Cây cơ bản

```plantuml
@startuml
top to bottom direction
skinparam shadowing false
skinparam rectangle {
  RoundCorner 8
  BorderColor #444444
}

rectangle "Π\no.code, u.name, u.email, o.created_at,\no.total, p.method, p.paid_at" as P
rectangle "σ\no.user_id = u.id ∧ p.order_id = o.id\n∧ u.role = 'customer' ∧ o.status = 'done'\n∧ o.created_at >= '2026-11-01'\n∧ o.created_at < '2026-12-01'\n∧ p.status = 'paid'" as S
rectangle "×" as X2
rectangle "×" as X1
rectangle "orders" as O
rectangle "users" as U
rectangle "payments" as PM

P --> S
S --> X2
X2 --> X1
X2 --> PM
X1 --> O
X1 --> U
@enduml
```

---

### 5.1.C - Cây tối ưu (Heuristic)

```plantuml
@startuml
top to bottom direction
skinparam shadowing false
skinparam rectangle {
  RoundCorner 8
  BorderColor #444444
}

rectangle "Π\no.code, u.name, u.email, o.created_at,\no.total, p.method, p.paid_at" as P_root
rectangle "⋈\no.id = p.order_id" as J2

rectangle "Π\no.id, o.code, o.created_at,\no.total, u.name, u.email" as P_mid
rectangle "⋈\no.user_id = u.id" as J1

rectangle "Π\nid, code, user_id,\ncreated_at, total" as P_o
rectangle "σ\nstatus = 'done'\n∧ created_at >= '2026-11-01'\n∧ created_at < '2026-12-01'" as S_o
rectangle "orders" as O

rectangle "Π\nid, name, email" as P_u
rectangle "σ\nrole = 'customer'" as S_u
rectangle "users" as U

rectangle "Π\norder_id, method, paid_at" as P_p
rectangle "σ\nstatus = 'paid'" as S_p
rectangle "payments" as PM

P_root --> J2
J2 --> P_mid
J2 --> P_p

P_mid --> J1
J1 --> P_o
J1 --> P_u

P_o --> S_o
S_o --> O

P_u --> S_u
S_u --> U

P_p --> S_p
S_p --> PM
@enduml
```

---

###  5.2.B - Cây cơ bản

```plantuml
@startuml
top to bottom direction
skinparam shadowing false
skinparam rectangle {
  RoundCorner 8
  BorderColor #444444
}

rectangle "Π\no.code, o.created_at, pr.sku,\npr.name, oi.price, oi.qty" as P
rectangle "σ\npr.id = oi.product_id ∧ oi.order_id = o.id\n∧ pr.price >= 500000\n∧ oi.qty >= 2\n∧ o.status = 'done'" as S
rectangle "×" as X2
rectangle "×" as X1
rectangle "products" as PR
rectangle "order_items" as OI
rectangle "orders" as O

P --> S
S --> X2
X2 --> X1
X2 --> O
X1 --> PR
X1 --> OI
@enduml
```

---

### 5.2.C - Cây tối ưu (Heuristic)

```plantuml
@startuml
top to bottom direction
skinparam shadowing false
skinparam rectangle {
  RoundCorner 8
  BorderColor #444444
}

rectangle "Π\no.code, o.created_at, pr.sku,\npr.name, oi.price, oi.qty" as P_root
rectangle "⋈\noi.order_id = o.id" as J2

rectangle "Π\noi.order_id, pr.sku, pr.name,\noi.price, oi.qty" as P_mid
rectangle "⋈\npr.id = oi.product_id" as J1

rectangle "Π\nid, sku, name" as P_pr
rectangle "σ\nprice >= 500000" as S_pr
rectangle "products" as PR

rectangle "Π\norder_id, product_id,\nprice, qty" as P_oi
rectangle "σ\nqty >= 2" as S_oi
rectangle "order_items" as OI

rectangle "Π\nid, code, created_at" as P_o
rectangle "σ\nstatus = 'done'" as S_o
rectangle "orders" as O

P_root --> J2
J2 --> P_mid
J2 --> P_o

P_mid --> J1
J1 --> P_pr
J1 --> P_oi

P_pr --> S_pr
S_pr --> PR

P_oi --> S_oi
S_oi --> OI

P_o --> S_o
S_o --> O
@enduml
```