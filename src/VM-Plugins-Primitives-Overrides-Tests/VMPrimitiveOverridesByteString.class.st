"
I am a subclass of ByteString that changes nothing: Pharo's `String>>#substrings:` copies my pieces with `copyFrom:to:`, as instances of my class, where the UtilsPlugin would answer ByteStrings. `VMPrimitiveOverridesSubstringsTest` splits me: the override must leave me to Pharo's code.
"
Class {
	#name : 'VMPrimitiveOverridesByteString',
	#superclass : 'ByteString',
	#type : 'bytes',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}
