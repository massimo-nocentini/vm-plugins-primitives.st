Extension { #name : 'SystemNavigation' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SystemNavigation >> allImplementorsOf: aSelector [
	"Answer all the methods that implement the message aSelector."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the UtilsPlugin (version 1.4) selects the behaviors whose method dictionary has aSelector, and the others are asked (VMPrimitiveOverrides class>>#implementorsOf:in:); else, and when it cannot, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides implementorsChecks ifNotNil: [
		(VMPrimitiveOverrides implementorsOf: aSelector in: self allBehaviors) ifNotNil: [ :methods | ^ methods ] ].
	^ self allBehaviors
		select: [ :class | class includesSelector: aSelector ]
		thenCollect: [ :class | class >> aSelector ]
]
