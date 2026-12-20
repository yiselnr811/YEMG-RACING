extends SceneTree

const TEST_PORT := 28764
const MAX_REMOTE_CLIENTS := 9

func _initialize() -> void:
    call_deferred("_run_test")

func _run_test() -> void:
    var server_peer := ENetMultiplayerPeer.new()
    var server_error := server_peer.create_server(TEST_PORT, MAX_REMOTE_CLIENTS)
    if server_error != OK:
        push_error("ENET_CAPACITY_FAIL: no se pudo iniciar servidor: %s" % error_string(server_error))
        quit(1)
        return
    root.multiplayer.multiplayer_peer = server_peer

    var connected_count := 0
    root.multiplayer.peer_connected.connect(func(_peer_id: int): connected_count += 1)

    var client_nodes: Array[Node] = []
    var client_apis: Array[MultiplayerAPI] = []
    for index in range(MAX_REMOTE_CLIENTS):
        var client_node := Node.new()
        client_node.name = "CapacityClient%d" % index
        root.add_child(client_node)
        var client_api := MultiplayerAPI.create_default_interface()
        set_multiplayer(client_api, client_node.get_path())
        var client_peer := ENetMultiplayerPeer.new()
        var client_error := client_peer.create_client("127.0.0.1", TEST_PORT)
        if client_error != OK:
            push_error("ENET_CAPACITY_FAIL: cliente %d no inició: %s" % [index + 1, error_string(client_error)])
            quit(1)
            return
        client_api.multiplayer_peer = client_peer
        client_nodes.append(client_node)
        client_apis.append(client_api)

    for _frame in range(600):
        for client_api in client_apis:
            client_api.poll()
        if connected_count == MAX_REMOTE_CLIENTS:
            break
        await process_frame

    var server_count := root.multiplayer.get_peers().size()
    if connected_count != MAX_REMOTE_CLIENTS or server_count != MAX_REMOTE_CLIENTS:
        push_error("ENET_CAPACITY_FAIL: esperados 9 clientes; eventos=%d, peers=%d" % [connected_count, server_count])
        quit(1)
        return

    print("ENET_CAPACITY_OK: 1 anfitrión + 9 clientes = 10 jugadores simultáneos.")
    root.multiplayer.multiplayer_peer = null
    for index in range(client_apis.size()):
        client_apis[index].multiplayer_peer = null
        client_nodes[index].queue_free()
    quit(0)
