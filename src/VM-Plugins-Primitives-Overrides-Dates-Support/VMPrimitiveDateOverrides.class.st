"
I hold what the overrides of the arithmetic of dates share: their switch and the shortcut of `respondsTo: #asDateAndTime`. The overrides themselves are in the packages `VM-Plugins-Primitives-Overrides-Dates` (`DateAndTime>>#+`, `#dayMonthYearDo:`), `-Dates-Pharo12` and `-Dates-Pharo13` (`Date>>#addMonths:`), `-Dates-Pharo12to13` and `-Dates-Pharo14` (`Timespan>>#-`, `Date>>#addDays:` and, in Pharo 12 and 13, `DateAndTime>>#-`); the methods they send are in my package, `VM-Plugins-Primitives-Overrides-Dates-Support`, loaded before them.

None of these packages is in an older version of `BaselineOfVMPluginsPrimitives`, and none of their methods is in an older package: loading an older version over this one (or a branch of the repository made before the dates) leaves them as they are, and the dates keep working.

- The switch is the value of the global variable `VMPrimitiveDateOverridesActive`, which the overrides read as `VMPrimitiveDateOverridesActive == true`, without a message: true when `VMPrimitiveOverrides` is not hidden, false while `VMPrimitiveOverrides hidden: true` (which sets it through my `hidden:`), nil after I am removed from the system (my `unload`), and Pharo's code runs unless it is true. My package can therefore be removed and loaded again while the overrides stay: they do not send a message to me, nor any method of my package, until my `initialize` has set the switch again. `active` answers it, for the tests.
- `Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime` is the shortcut of `respondsTo: #asDateAndTime` that the subtractions send to the class of their operand: nil (ask `respondsTo:`) for every class but those of Pharo whose answer is known (see `respondsToAsDateAndTime:`), at once (a quick method) for a subclass of Date or DateAndTime, after one comparison for a subclass of the others.

The class-side variable `active` is not used: the version before the global variable kept the switch there, and its method `active` read it; keeping the variable lets an image with that version load this one in place (without it, the class would change shape before its methods, and that `active`, still sent by the overrides, would read a variable that no longer exists, in Pharo 12 and 13).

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
	"The switch of the overrides of dates, the value of the global variable VMPrimitiveDateOverridesActive, which they read: true when they run their fast paths, that is when VMPrimitiveOverrides is not hidden; false when hidden; nil before I am initialized and after I am removed"

	^ Smalltalk globals at: #VMPrimitiveDateOverridesActive ifAbsent: [ nil ]
]

{ #category : 'switch' }
VMPrimitiveDateOverrides class >> hidden: aBoolean [
	"true: the overrides of dates run Pharo's code. Sent by VMPrimitiveOverrides class>>#hidden:"

	Smalltalk globals at: #VMPrimitiveDateOverridesActive put: aBoolean ~~ true
]

{ #category : 'class initialization' }
VMPrimitiveDateOverrides class >> initialize [

	self hidden: VMPrimitiveOverrides hidden
]

{ #category : 'chronology' }
VMPrimitiveDateOverrides class >> respondsToAsDateAndTime: anObject [
	"What anObject respondsTo: #asDateAndTime answers (Object>>#respondsTo:, Behavior>>#canUnderstand:), when the class of anObject is exactly one of Pharo's: true for a Date, a DateAndTime, a Month, a Week, a Year, a Schedule or a Timespan (Timespan>>#asDateAndTime, DateAndTime>>#asDateAndTime); for a Duration, a Time, a number of Pharo's classes (SmallInteger, LargePositiveInteger, LargeNegativeInteger, SmallFloat64, BoxedFloat64, Fraction, ScaledDecimal) or a string of Pharo's classes (ByteString, WideString, ByteSymbol, WideSymbol), whether a class of its chain has a method #asDateAndTime (Pharo's Durations and numbers have not, an extension may add one), looked up in the method dictionaries, in a loop. nil for anything else, of which Timespan>>#- and DateAndTime>>#- ask respondsTo: as Pharo's code does: nil, proxies, the subclasses of these classes and every other class. The subtractions test a Date and a DateAndTime, then send Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime to the class of their operand, as here"

	| class |
	class := anObject class.
	(class == Date or: [ class == DateAndTime ]) ifTrue: [ ^ true ].
	^ class vmPrimitiveInstancesRespondToAsDateAndTime
]

{ #category : 'class initialization' }
VMPrimitiveDateOverrides class >> unload [
	"Sent when I am removed from the system (Class>>#removeFromSystem:, before the extension methods of my package are removed): the switch becomes nil, so that the overrides of dates run Pharo's code and send none of the methods of my package, which are removed, then loaded again with me, before my initialize sets the switch"

	(Smalltalk globals includesKey: #VMPrimitiveDateOverridesActive) ifTrue: [
		Smalltalk globals at: #VMPrimitiveDateOverridesActive put: nil ]
]
