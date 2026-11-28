Extension { #name : 'String' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
String class >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"For exactly ByteString, WideString, ByteSymbol or WideSymbol, whether a class of its chain has a method #asDateAndTime (String>>#asDateAndTime); nil for String and its other subclasses, which may answer otherwise (Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime)"

	^ (self == ByteString or: [ self == WideString or: [ self == ByteSymbol or: [ self == WideSymbol ] ] ]) ifTrue: [
		  self vmPrimitiveLooksUpAsDateAndTime ]
]
