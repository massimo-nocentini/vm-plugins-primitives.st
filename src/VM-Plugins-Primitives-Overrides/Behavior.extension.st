Extension { #name : 'Behavior' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
Behavior >> canUnderstand: selector [
	"Answer whether the receiver's instances can respond to the message whose selector
	is the argument."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides), behind respondsTo:: the UtilsPlugin (version 1.4) reads the method dictionaries of the receiver and of its superclasses as Pharo's code reads them (VMPrimitiveOverrides class>>#primCanUnderstand:in:dictionaryClass:); else, and when it answers nil, Pharo's code below, unchanged, runs"

	<reflection: 'Message sending and code execution - Method lookup'>
	VMPrimitiveOverrides hidden ifFalse: [
		(VMPrimitiveOverrides primCanUnderstand: selector in: self dictionaryClass: MethodDictionary)
			ifNotNil: [ :found | ^ found ] ].
	^ self
		classAndMethodFor: selector
		do: [ :c :m | true ]
		ifAbsent: [ false ]
]
