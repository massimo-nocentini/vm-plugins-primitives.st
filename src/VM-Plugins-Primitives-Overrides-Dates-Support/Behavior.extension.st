Extension { #name : 'Behavior' }

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Behavior >> vmPrimitiveInstancesRespondToAsDateAndTime [
	"What an instance of exactly me answers to respondsTo: #asDateAndTime, when I am a class of Pharo for which it is known (see VMPrimitiveDateOverrides class>>#respondsToAsDateAndTime:, and the methods of this selector in their metaclasses); nil otherwise: the subtractions of dates, which send me this, then ask respondsTo:, as Pharo's code does. A quick method, without a frame, for every other class, and for the subclasses of Date and DateAndTime (Date class and DateAndTime class have a quick method too)"

	^ nil
]

{ #category : '*VM-Plugins-Primitives-Overrides-Dates-Support' }
Behavior >> vmPrimitiveLooksUpAsDateAndTime [
	"Whether a class of my chain has a method #asDateAndTime, looked up in the method dictionaries as Behavior>>#lookupSelector: does, without its blocks: what an instance of mine answers to respondsTo: #asDateAndTime while Object>>#respondsTo: and Behavior>>#canUnderstand: are Pharo's"

	| class |
	class := self.
	[ class == nil ] whileFalse: [
		(class methodDict includesKey: #asDateAndTime) ifTrue: [ ^ true ].
		class := class superclass ].
	^ false
]
