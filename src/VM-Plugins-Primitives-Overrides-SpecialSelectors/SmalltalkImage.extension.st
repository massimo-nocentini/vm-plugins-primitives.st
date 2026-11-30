Extension { #name : 'SmalltalkImage' }

{ #category : '*VM-Plugins-Primitives-Overrides-SpecialSelectors' }
SmalltalkImage >> specialSelectorIndexOrNil: selector [
	"Override of Pharo's method (System-Support), sent by the searches of senders and references once per query (SystemNavigation>>#allReferencesTo: in Pharo 12 to 14, ClyMessageSendersQuery), once per behavior (Behavior>>#thoroughWhichMethodsReferTo:, behind SystemNavigation>>#allReferencesTo:do:, #allReferencesTo:in:, Behavior>>#allCallsOn:, ClassDescription>>#allLocalCallsOn:; SystemNavigation>>#allReferencesTo: in Pharo 15) or once per method (CompiledCode>>#hasSelector:): the code below compares selector with the 32 special selectors one by one. The fast path answers nil at once when no slot of the Array that holds them, interleaved with their argument counts (Smalltalk specialObjectsArray at: 24, which specialSelectorAt: and specialSelectorSize read), is selector, by primitive 132 (instVarsInclude:, a scan of the slots by identity); the code below never answers an index then. Else it runs the loop of the code below on that Array itself, its odd slots 1, 3, ..., up to size // 2 * 2 - 1, which are those that specialSelectorAt: reads for the indices 1 to specialSelectorSize, compared by ==, without the two messages per index of the code below: the same index, the first one, or nil (for an argument count). One difference: primitive 132 compares the slots with selector as they are, without following a forwarder, which == follows, so for a forwarder to a special selector (left in a slot by a becomeForward: onto that Symbol, until the next garbage collection) the fast path answers nil and the code below its index. When VMPrimitiveOverrides hidden, Pharo's code below, unchanged, runs. In a package of its own, so that loading an older version of the overrides, which has not got this method, leaves it in place"

	VMPrimitiveOverrides hidden ifFalse: [
		| specialSelectors |
		specialSelectors := Smalltalk specialObjectsArray at: 24.
		(specialSelectors instVarsInclude: selector) ifFalse: [ ^ nil ].
		1 to: specialSelectors size // 2 do: [ :index |
			(specialSelectors at: index * 2 - 1) == selector ifTrue: [ ^ index ] ].
		^ nil ].
	1 to: Smalltalk specialSelectorSize do:
		[:index |
		(Smalltalk specialSelectorAt: index) == selector
			ifTrue: [^index ]].
	^ nil
]
