Extension { #name : 'ZipEncoder' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
ZipEncoder >> privateSendBlock: literalStream with: distanceStream with: litTree with: distTree [
	"Send the current block using the encodings from the given literal/length and distance tree"

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the block encoder of the ZipPlugin, which Pharo 12 to 14 call here and Pharo 15 no longer does. The primitive stops when the receiver's buffer is full, and sendBlock:with:with:with: calls it again after commit. The code after it is Pharo's, the same in Pharo 12 to 15; it runs when the VM has no ZipPlugin, and when the primitive fails"

	<primitive: 'primitiveZipSendBlock' module: 'ZipPlugin'>
	| lit dist code extra sum |
	sum := 0.
	[ lit := literalStream next.
	  dist := distanceStream next.
	  lit isNil ] whileFalse:[
		dist = 0 ifTrue:["lit is a literal"
			sum := sum + 1.
			self nextBits: (litTree bitLengthAt: lit)
				put: (litTree codeAt: lit).
		] ifFalse:["lit is match length"
			sum := sum + lit + MinMatch.
			code := (MatchLengthCodes at: lit + 1).
			self nextBits: (litTree bitLengthAt: code)
				put: (litTree codeAt: code).
			extra := ExtraLengthBits at: code-NumLiterals.
			extra = 0 ifFalse:[
				lit := lit - (BaseLength at: code-NumLiterals).
				self nextBits: extra put: lit.
			].
			dist := dist - 1.
			code := dist < 256
				ifTrue:[ DistanceCodes at: dist + 1]
				ifFalse:[ DistanceCodes at: 257 + (dist bitShift: -7) ].
			"self assert:[code < MaxDistCodes]."
			self nextBits: (distTree bitLengthAt: code)
				put: (distTree codeAt: code).
			extra := ExtraDistanceBits at: code+1.
			extra = 0 ifFalse:[
				dist := dist - (BaseDistance at: code+1).
				self nextBits: extra put: dist.
			].
		].
	].
	^sum
]
