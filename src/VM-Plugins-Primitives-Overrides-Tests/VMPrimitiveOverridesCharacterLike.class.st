"
I am an object that is not a Character and answers true to `isCharacter`, as `FileReference` and `DiskDirectoryEntry` do for a character device. `VMPrimitiveOverridesRegexTest` puts me in the streams that a matcher searches: the overrides must answer what Pharo's code answers for me.
"
Class {
	#name : 'VMPrimitiveOverridesCharacterLike',
	#superclass : 'Object',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'converting' }
VMPrimitiveOverridesCharacterLike >> asUppercase [
	"Myself, as for a Character that has no upper case: the matchers that ignore the case send it to every element"

	^ self
]

{ #category : 'testing' }
VMPrimitiveOverridesCharacterLike >> isCharacter [

	^ true
]
