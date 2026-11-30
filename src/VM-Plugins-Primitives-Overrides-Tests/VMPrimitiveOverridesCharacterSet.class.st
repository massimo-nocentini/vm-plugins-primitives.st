"
I am a CharacterSet whose `includes:` answers the opposite of the map that I share with CharacterSet. `VMPrimitiveOverridesSubstringsTest` splits strings by me: the override must leave me to Pharo's code, which sends me `includes:`.
"
Class {
	#name : 'VMPrimitiveOverridesCharacterSet',
	#superclass : 'CharacterSet',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'testing' }
VMPrimitiveOverridesCharacterSet >> includes: aCharacter [

	^ (super includes: aCharacter) not
]
