"
A servers presenter whose new servers export no observability, so a test can create one without writing into the image directory.
"
Class {
	#name : 'MCPServersPresenterTestDouble',
	#superclass : 'MCPServersPresenter',
	#category : 'MCP-UI-Tests-Support',
	#package : 'MCP-UI-Tests',
	#tag : 'Support'
}

{ #category : 'actions' }
MCPServersPresenterTestDouble >> newServerOnPort: aPortNumber [

	^ (super newServerOnPort: aPortNumber)
		  observabilityExportDirectory: nil;
		  yourself
]
