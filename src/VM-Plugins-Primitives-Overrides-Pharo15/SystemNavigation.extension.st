Extension { #name : 'SystemNavigation' }

{ #category : '*VM-Plugins-Primitives-Overrides-Pharo15' }
SystemNavigation >> allReferencesTo: aLiteral [
	"Answer all the methods that refer to aLiteral even deeply embedded in literal array."

	"Override of Pharo's method (System-Support), behind allSendersOf:, allCallsOn: and the searches of senders and references of the tools: the code below, Pharo 15's, sends specialSelectorIndexOrNil: and isKindOf: Symbol about aLiteral once for every behavior of the image (22,304 in Pharo 15), where Pharo 12 to 14 sent specialSelectorIndexOrNil: once. Their answers depend on aLiteral only: the fast path sends each once, before the loop, and then, for every behavior in the same order, the same visibleSelectorForSymbol: to its package when aLiteral is a Symbol and the same thoroughWhichMethodsReferTo:specialIndex: as the code below, whose answers flatCollect: puts together. The same methods, in the same order. When VMPrimitiveOverrides hidden, or for a literal whose class does not inherit from Object (read without a message: it may not understand isKindOf:, which Pharo's code then signals once per behavior), Pharo's code below, unchanged, runs"

	| specialIndex |
	VMPrimitiveOverrides hidden ifFalse: [
		(aLiteral class includesBehavior: Object) ifTrue: [
			| isSymbol |
			specialIndex := Smalltalk specialSelectorIndexOrNil: aLiteral.
			isSymbol := aLiteral isKindOf: Symbol.
			^ self allBehaviors flatCollect: [ :class |
				  class
					  thoroughWhichMethodsReferTo: (isSymbol
							   ifTrue: [ class package visibleSelectorForSymbol: aLiteral ]
							   ifFalse: [ aLiteral ])
					  specialIndex: specialIndex ] ] ].
	"for speed we check the special selectors here once per class"
	^ self allBehaviors flatCollect: [ :class |
			| targetLiteral |
			targetLiteral := aLiteral.
			(targetLiteral isKindOf: Symbol) ifTrue: [ 
				targetLiteral := class package visibleSelectorForSymbol: aLiteral ].
			specialIndex := Smalltalk specialSelectorIndexOrNil: aLiteral.
			class thoroughWhichMethodsReferTo: targetLiteral specialIndex: specialIndex ]
]
