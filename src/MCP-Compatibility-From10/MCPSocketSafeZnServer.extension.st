Extension { #name : 'MCPSocketSafeZnServer' }

{ #category : '*MCP-Compatibility-From10' }
MCPSocketSafeZnServer >> localOptions [
	"A server started before it had options of this kind, by an older MCP, keeps the values of those it had."

	(newOptions isKindOf: MCPServerOptions) ifFalse: [
		newOptions := MCPServerOptions over: (newOptions ifNil: [ ZnOptions globalDefault ]) ].
	^ newOptions
]

{ #category : '*MCP-Compatibility-From10' }
MCPSocketSafeZnServer >> maximumEntitySize [
	"The most bytes a request body may hold. From Pharo 10 on, Zinc keeps it in the options it serves a request with; Pharo 9's ZnServer answers it itself."

	^ ZnCurrentOptions at: #maximumEntitySize
]

{ #category : '*MCP-Compatibility-From10' }
MCPSocketSafeZnServer >> releaseServerSocket [
	"The options are this server's, whichever process stops it: Zinc reads one here, which its default options may lack."

	self withDynamicVariablesDo: [ super releaseServerSocket ]
]
