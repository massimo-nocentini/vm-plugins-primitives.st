Extension { #name : 'SmalltalkImage' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
SmalltalkImage >> specialSelectorIndexOrNil: selector [
	"Override of Pharo's method (System-Support), sent by the searches of senders and references once per query (SystemNavigation>>#allReferencesTo: in Pharo 12 to 14, ClyMessageSendersQuery), once per behavior (Behavior>>#thoroughWhichMethodsReferTo:, behind SystemNavigation>>#allReferencesTo:do:, #allReferencesTo:in:, Behavior>>#allCallsOn:, ClassDescription>>#allLocalCallsOn:; SystemNavigation>>#allReferencesTo: in Pharo 15) or once per method (CompiledCode>>#hasSelector:): the code below compares selector with the 32 special selectors one by one. The fast path answers nil at once when no slot of the Array that holds them, interleaved with their argument counts (Smalltalk specialObjectsArray at: 24, which specialSelectorAt: and specialSelectorSize read), is selector, by primitive 132 (instVarsInclude:, a scan of the slots by identity); the code below never answers an index then. Else, and when VMPrimitiveOverrides hidden, Pharo's code below, unchanged, runs"

	VMPrimitiveOverrides hidden ifFalse: [
		((Smalltalk specialObjectsArray at: 24) instVarsInclude: selector) ifFalse: [ ^ nil ] ].
	1 to: Smalltalk specialSelectorSize do:
		[:index |
		(Smalltalk specialSelectorAt: index) == selector
			ifTrue: [^index ]].
	^ nil
]
