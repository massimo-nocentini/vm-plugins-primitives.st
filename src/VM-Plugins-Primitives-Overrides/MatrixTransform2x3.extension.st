Extension { #name : 'MatrixTransform2x3' }

{ #category : '*VM-Plugins-Primitives-Overrides' }
MatrixTransform2x3 >> isPureTranslation [
	"Return true if the receiver specifies no rotation or scaling."

	"Override of Pharo's method (VM-Plugins-Primitives-Overrides): the Smalltalk code compares a21 with 0 and a22 with 1, as the Matrix2x3Plugin does; Pharo's compares a22 with 0 and a21 with 1, so that without the plugin no matrix with a scale (the identity among them) is a translation"

	<primitive: 'primitiveIsPureTranslation' module: 'Matrix2x3Plugin'>
	^self a11 = 1.0 and:[self a12 = 0.0 and:[self a21 = 0.0 and:[self a22 = 1.0]]]
]
