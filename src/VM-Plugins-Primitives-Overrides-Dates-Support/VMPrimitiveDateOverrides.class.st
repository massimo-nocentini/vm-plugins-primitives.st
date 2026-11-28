"
I hold what the overrides of the arithmetic of dates share: their switch and the shortcut of `respondsTo: #asDateAndTime`. The overrides themselves are in the packages `VM-Plugins-Primitives-Overrides-Dates` (`DateAndTime>>#+`, `#dayMonthYearDo:`), `-Dates-Pharo12` and `-Dates-Pharo13` (`Date>>#addMonths:`), `-Dates-Pharo12to13` and `-Dates-Pharo14` (`Timespan>>#-`, `Date>>#addDays:` and, in Pharo 12 and 13, `DateAndTime>>#-`); the methods they send are in my package, `VM-Plugins-Primitives-Overrides-Dates-Support`, loaded before them.

None of these packages is in an older version of `BaselineOfVMPluginsPrimitives`, and none of their methods is in an older package: loading an older version over this one (or a branch of the repository made before the dates) leaves them as they are, and the dates keep working.

- `VMPrimitiveDateOverrides active` is the switch that the overrides read, as `active == true`: a quick method that answers a class-side variable, without a frame, which matters where the fast path saves only a few sends (`dayMonthYearDo:` of a midnight). It is nil before I am initialized (Pharo's code then runs), and false while `VMPrimitiveOverrides hidden: true`, which sets it through `hidden:`.

Unloading these packages removes the methods of Pharo they replaced (Monticello does not put back the method an extension replaced), which Pharo needs: see the README.
"
Class {
	#name : 'VMPrimitiveDateOverrides',
	#superclass : 'Object',
	#classInstVars : [
		'active'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Dates-Support',
	#package : 'VM-Plugins-Primitives-Overrides-Dates-Support'
}

{ #category : 'switch' }
VMPrimitiveDateOverrides class >> active [
	"true when the overrides of dates run their fast paths, that is when VMPrimitiveOverrides is not hidden; false when hidden; nil before I am initialized. Sent, with == true, by every override of dates: a quick return of a variable, without a frame"

	^ active
]

{ #category : 'switch' }
VMPrimitiveDateOverrides class >> hidden: aBoolean [
	"true: the overrides of dates run Pharo's code. Sent by VMPrimitiveOverrides class>>#hidden:"

	active := aBoolean ~~ true
]

{ #category : 'class initialization' }
VMPrimitiveDateOverrides class >> initialize [

	active := VMPrimitiveOverrides hidden not
]

{ #category : 'chronology' }
VMPrimitiveDateOverrides class >> respondsToAsDateAndTime: anObject [
	"What anObject respondsTo: #asDateAndTime answers (Object>>#respondsTo:, Behavior>>#canUnderstand:), when the class of anObject is exactly one of Pharo's: true for a Date, a DateAndTime, a Month, a Week, a Year, a Schedule or a Timespan (Timespan>>#asDateAndTime, DateAndTime>>#asDateAndTime); for a Duration or a number of Pharo's classes (SmallInteger, LargePositiveInteger, LargeNegativeInteger, SmallFloat64, BoxedFloat64, Fraction, ScaledDecimal), whether a class of its chain has a method #asDateAndTime (Pharo's have not, an extension may add one), looked up in the method dictionaries, in a loop. nil for anything else, of which Timespan>>#- and DateAndTime>>#- ask respondsTo: as Pharo's code does: nil, proxies, the subclasses of these classes and every other class"

	| class |
	class := anObject class.
	(class == Date or: [ class == DateAndTime ]) ifTrue: [ ^ true ].
	(class == Duration or: [ class == SmallInteger ]) ifFalse: [
		(class == Month or: [ class == Week or: [ class == Year or: [ class == Timespan or: [ class == Schedule ] ] ] ]) ifTrue: [ ^ true ].
		(class == SmallFloat64 or: [
			 class == BoxedFloat64 or: [
				 class == Fraction or: [ class == LargePositiveInteger or: [ class == LargeNegativeInteger or: [ class == ScaledDecimal ] ] ] ] ])
			ifFalse: [ ^ nil ] ].
	[ class == nil ] whileFalse: [
		(class methodDict includesKey: #asDateAndTime) ifTrue: [ ^ true ].
		class := class superclass ].
	^ false
]
