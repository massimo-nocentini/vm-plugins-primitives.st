Extension { #name : 'SystemNavigation' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SystemNavigation >> allImplementorsOf: aSelector [
	"Answer all the methods that implement the message aSelector."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the UtilsPlugin (version 1.4) selects the behaviors whose method dictionary has aSelector, and the others are asked, one after the other in their order, as Pharo's code asks them (VMPrimitiveOverrides class>>#implementorsOf:in:checks:); else Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides implementorsChecks ifNotNil: [ :checks |
		^ VMPrimitiveOverrides implementorsOf: aSelector in: self allBehaviors checks: checks ].
	^ self allBehaviors
		select: [ :class | class includesSelector: aSelector ]
		thenCollect: [ :class | class >> aSelector ]
]
