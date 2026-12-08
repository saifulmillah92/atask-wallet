# Specs must never reach the network; stub every external call explicitly.
WebMock.disable_net_connect!(allow_localhost: true)
