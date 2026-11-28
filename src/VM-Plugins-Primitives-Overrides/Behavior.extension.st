Extension { #name : 'Behavior' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
Behavior >> canUnderstand: selector [
	"Answer whether the receiver's instances can respond to the message whose selector
	is the argument."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind respondsTo:: the UtilsPlugin (version 1.4) reads the method dictionaries of the receiver and of its superclasses as Pharo's code reads them, where the lookups of the messages that code sends reach Pharo's methods (VMPrimitiveOverrides class>>#primCanUnderstand:in:checks:; its answer 0 means that they reach them for no behavior: VMPrimitiveOverrides class>>#lookupFailed:); else, and when it answers nil, Pharo's code below, unchanged, runs"

	<reflection: 'Message sending and code execution - Method lookup'>
	VMPrimitiveOverrides lookupChecks ifNotNil: [ :checks |
		(VMPrimitiveOverrides primCanUnderstand: selector in: self checks: checks) ifNotNil: [ :found |
			found == 0 ifFalse: [ ^ found ].
			VMPrimitiveOverrides lookupFailed: checks ] ].
	^ self
		classAndMethodFor: selector
		do: [ :c :m | true ]
		ifAbsent: [ false ]
]
