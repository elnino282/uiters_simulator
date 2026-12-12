class_name AndroidSignInStandIn
extends RefCounted
## Stands in for the Android plugin (android/uiters_signin): the same signals and methods as its Kotlin class.

signal token_received(token: String)
signal sign_in_failed(kind: String)

## The client ids signIn() was asked for, and the nonces.
var asked: Array[String] = []
var nonces: Array[String] = []
var stored := ""
var sign_outs := 0


func signIn(client_id: String, nonce: String) -> void:
	asked.append(client_id)
	nonces.append(nonce)


func signOut() -> void:
	sign_outs += 1


func saveSession(token: String) -> void:
	stored = token


func loadSession() -> String:
	return stored
