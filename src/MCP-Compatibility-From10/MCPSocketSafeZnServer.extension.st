Extension { #name : 'MCPSocketSafeZnServer' }

{ #category : '*MCP-Compatibility-From10' }
MCPSocketSafeZnServer >> maximumEntitySize [
	"The most bytes a request body may hold. From Pharo 10 on, Zinc keeps it in the options it serves a request with; Pharo 9's ZnServer answers it itself."

	^ ZnCurrentOptions at: #maximumEntitySize
]
