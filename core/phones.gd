class_name Phones extends Node
# Phones as controllers: they open the page web/page/p.html and join the same room as everybody else. They always belong to the host.
var con := {}                          # connection -> true
var key := {}                          # connection -> stays the same when the phone comes back

func url() -> String: return Net.home() + "/p#" + Game.me.net.code
func send(id: int, d: Dictionary) -> void: Game.me.net.send_text(id, d)
func came(p: int) -> void: con[p] = true; key[p] = str(p)
func left(p: int) -> void: con.erase(p); Game.me.phone_gone(p)
func stop() -> void: con.clear(); key.clear()
