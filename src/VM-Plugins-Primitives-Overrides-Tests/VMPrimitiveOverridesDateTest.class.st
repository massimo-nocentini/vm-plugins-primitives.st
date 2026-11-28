"
I check the overrides of the arithmetic of dates (`Timespan>>#-`, `DateAndTime>>#-` in Pharo 12 and 13, `Date>>#addDays:`, `Date>>#addMonths:`, `DateAndTime>>#+`, `#julianDayOffset` and `#dayMonthYearDo:`): each answers what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`. They need no plugin, so nothing is skipped.

The answers are compared by `fingerprintOf:`: the class, and for Timespans, DateAndTimes and Durations every variable, recursively, and whether the offset of the answer is the very object of the receiver's; errors by their classes. The inputs are random days of the years 1 to 3000 and days around the ends of the range of the fast paths (the year 1, the julian day 1e9) and outside it (before the year 1, at the julian days of the year -4713, beyond 1e9), at offsets of whole hours, of seconds, of more than a day, with nanoseconds; starts that are not midnights; counts of days and months small, large, beyond the range, LargeIntegers, Fractions, Floats and nil; and every kind of operand of `-`: Dates, DateAndTimes, Durations, Timespans, Months, Weeks, Years, numbers, nil, strings, proxies (`VMPrimitiveOverridesDateProxy`), a class of a user that understands `asDateAndTime` (`VMPrimitiveOverridesTimestamp`), a subclass of Date (`VMPrimitiveOverridesDate`), and Durations when an extension method `asDateAndTime` is added to Magnitude.
"
Class {
	#name : 'VMPrimitiveOverridesDateTest',
	#superclass : 'TestCase',
	#instVars : [
		'random'
	],
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'helpers' }
VMPrimitiveOverridesDateTest >> assertSameAnswer: aBlock for: anObject [
	"aBlock answers the same with the overrides as with Pharo's code, for the receiver anObject"

	| fast pharo |
	fast := self outcomeOf: aBlock for: anObject.
	pharo := self pharo: [ self outcomeOf: aBlock for: anObject ].
	self assert: fast equals: pharo
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> counts [
	"Counts of days or of months: small, large, beyond the range of the fast paths, and not SmallIntegers"

	^ ((1 to: 6) collect: [ :i | (random nextInteger: 2001) - 1001 ]) ,
	  ((1 to: 3) collect: [ :i | (random nextInteger: 2000001) - 1000001 ]) ,
	  { 0. 1. -1. 12. -12. 13. 1000000000. -1000000000. 2 raisedTo: 62. (2 raisedTo: 70) negated. 1 / 2. 1.5. -2.25. nil }
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> dateAndTimes [
	"DateAndTimes of random times of the days of julianDays, with or without nanoseconds, and odd ones: seconds and offsets that are Fractions or Floats, a LargeInteger day"

	| dateAndTimes |
	dateAndTimes := OrderedCollection new.
	self julianDays do: [ :jdn |
		dateAndTimes add: (DateAndTime basicNew
				 setJdn: jdn
				 seconds: (random nextInteger: 86400) - 1
				 nano: ((random nextInteger: 2) = 1
						  ifTrue: [ 0 ]
						  ifFalse: [ (random nextInteger: 1000000000) - 1 ])
				 offset: (self offsets atRandom: random);
				 yourself) ].
	dateAndTimes
		add: (DateAndTime basicNew setJdn: 2460000 seconds: 1 / 2 nano: 0 offset: 1 hours; yourself);
		add: (DateAndTime basicNew setJdn: 2460000 seconds: 86399.5 nano: 0 offset: 1 hours; yourself);
		add: (DateAndTime basicNew setJdn: 2460000 seconds: 100 nano: 0 offset: (Duration basicNew seconds: 7 / 2 nanoSeconds: 0); yourself);
		add: (DateAndTime basicNew setJdn: 2460000 seconds: 100 nano: 0 offset: (Duration basicNew seconds: 3600.5 nanoSeconds: 0); yourself);
		add: (DateAndTime basicNew setJdn: (2 raisedTo: 64) seconds: 100 nano: 0 offset: 1 hours; yourself);
		add: DateAndTime now;
		add: (DateAndTime year: 2024 month: 2 day: 29 hour: 23 minute: 59 second: 59 offset: -3 hours).
	^ dateAndTimes
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> dates [
	"Dates of julianDays at random offsets, starting at their midnights, and Dates that start at other times, or at DateAndTimes whose seconds and nanoseconds are out of their ranges; a Date of a subclass"

	| dates |
	dates := OrderedCollection new.
	self julianDays do: [ :jdn |
		| start |
		start := DateAndTime basicNew
			         setJdn: jdn
			         seconds: (random nextInteger: 86400) - 1
			         nano: 0
			         offset: (self offsets atRandom: random);
			         yourself.
		dates add: (Date starting: start).
		(random nextInteger: 8) = 1 ifTrue: [ dates add: (Date starting: start duration: (Duration days: 1)) ] ].
	dates
		add: (Date year: 2024 month: 2 day: 29);
		add: (Date year: 2023 month: 1 day: 31);
		add: (Date year: 1 month: 1 day: 1);
		add: (Date year: 0 month: 12 day: 31);
		add: (Date year: -5 month: 2 day: 29);
		add: Date today;
		add: (Date starting: (self rawDateAndTime: { 2460000. 90000. 0. 1 hours }) duration: (Duration days: 1));
		add: (Date starting: (self rawDateAndTime: { 2460000. -10. 2000000001. -2 hours }) duration: (Duration days: 1));
		add: (Date starting: (self rawDateAndTime: { 2460000. 100. -5. Duration zero }) duration: (Duration days: 1));
		add: (Date starting: (self rawDateAndTime: { 2460000. 86399. 2000000000. Duration zero }) duration: (Duration days: 1));
		add: (Date starting: (self rawDateAndTime: { 2460000. 0. -1. Duration zero }) duration: (Duration days: 1));
		add: (VMPrimitiveOverridesDate starting: (DateAndTime year: 2020 month: 3 day: 31)).
	^ dates
]

{ #category : 'helpers' }
VMPrimitiveOverridesDateTest >> fingerprintOf: anObject [
	"What two answers share when they are the same: the class, and for Timespans, DateAndTimes and Durations their variables, recursively, so that 1 and 1.0 differ"

	| class |
	class := anObject class.
	(class includesBehavior: Timespan) ifTrue: [
		^ {
			  class.
			  (self fingerprintOf: anObject start).
			  (self fingerprintOf: anObject duration) } ].
	(class includesBehavior: DateAndTime) ifTrue: [
		^ {
			  class.
			  (self fingerprintOf: anObject julianDayNumberUTC).
			  (self fingerprintOf: anObject secondsSinceMidnightUTC).
			  (self fingerprintOf: anObject nanoSecond).
			  (self fingerprintOf: anObject offset) } ].
	(class includesBehavior: Duration) ifTrue: [
		^ {
			  class.
			  (self fingerprintOf: anObject asSeconds).
			  (self fingerprintOf: anObject nanoSeconds) } ].
	^ {
		  class.
		  anObject }
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> julianDays [
	"Random days of the years 1 to 3000, days around the ends of the range of DateAndTime class>>#midnightOfJulianDayOrNil:offset: (1721426, the 1 January of the year 1, and 1e9), and days outside it: before the year 1, around -32045 (where the julian days of Pharo stop being inverses), negative, beyond 1e9"

	^ ((1 to: 500) collect: [ :i | 1721425 + (random nextInteger: 1095727) ]) ,
	  ((1721420 to: 1721432) , (999999995 to: 1000000005) , (-32050 to: -32040)) asArray ,
	  { 0. -1. 1. -1000000. 1721058. 1721059. 1721060. 2299160. 2299161. 2440588. 2451545. 2460000. 999000000. 1500000000 }
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> offsets [
	"Offsets of whole hours, half hours, seconds, beyond a day, with nanoseconds"

	^ {
		  Duration zero.
		  1 hours.
		  -1 hours.
		  -5 hours.
		  5 hours + 30 minutes.
		  14 hours.
		  -12 hours.
		  1 seconds.
		  -1 seconds.
		  23 hours + 59 minutes + 59 seconds.
		  2 days + 1 hours.
		  -3 days.
		  Duration seconds: 3600 nanoSeconds: 7 }
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> operandsOfSubtraction [
	"Every kind of operand of Timespan>>#- and DateAndTime>>#-"

	| date dateAndTime |
	date := Date year: 2021 month: 3 day: 7.
	dateAndTime := DateAndTime year: 2022 month: 11 day: 30 hour: 13 minute: 14 second: 15 offset: 2 hours.
	^ (self dates first: 12) , (self dateAndTimes first: 12) , (self offsets collect: [ :each | each negated ]) , {
		  3 days.
		  (Duration seconds: 100 nanoSeconds: 999999999).
		  (Duration seconds: -100 nanoSeconds: -1).
		  (Timespan starting: dateAndTime duration: 3 hours).
		  (Month year: 2020 month: 2).
		  (Week starting: date).
		  (Year year: 2000).
		  3.
		  0.
		  1 / 2.
		  2.5.
		  nil.
		  'abc'.
		  #asDateAndTime.
		  Object new.
		  (VMPrimitiveOverridesDateProxy on: date).
		  (VMPrimitiveOverridesDateProxy on: dateAndTime).
		  (VMPrimitiveOverridesDateProxy on: 2 hours).
		  (VMPrimitiveOverridesTimestamp on: dateAndTime).
		  (VMPrimitiveOverridesDate starting: dateAndTime) }
]

{ #category : 'helpers' }
VMPrimitiveOverridesDateTest >> outcomeOf: aBlock for: anObject [
	"The fingerprint of what aBlock answers for anObject, with whether the offset of the answer is the very object of anObject's, or the class of its error"

	^ [
	  | answer |
	  answer := aBlock value: anObject.
	  {
		  #value.
		  (self fingerprintOf: answer).
		  (self sharesTheOffsetOf: anObject with: answer) } ]
		  on: Error , Warning
		  do: [ :error |
			  {
				  #error.
				  error class } ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesDateTest >> pharo: aBlock [
	"The value of aBlock with Pharo's code"

	| hidden |
	hidden := VMPrimitiveOverrides hidden.
	VMPrimitiveOverrides hidden: true.
	^ aBlock ensure: [ VMPrimitiveOverrides hidden: hidden ]
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> rawDateAndTime: variables [
	"A DateAndTime with these julian day number, seconds, nanoseconds and offset, not normalized as DateAndTime>>#setJdn:seconds:nano:offset: would"

	| dateAndTime |
	dateAndTime := DateAndTime basicNew.
	#( #julianDayNumber #seconds #nanos #offset ) with: variables do: [ :name :value | dateAndTime instVarNamed: name put: value ].
	^ dateAndTime
]

{ #category : 'running' }
VMPrimitiveOverridesDateTest >> setUp [

	super setUp.
	VMPrimitiveOverrides hidden: false.
	random := Random seed: 20261128
]

{ #category : 'helpers' }
VMPrimitiveOverridesDateTest >> sharesTheOffsetOf: anObject with: anAnswer [
	"Whether the offset of anAnswer, a Timespan or a DateAndTime, is the very object of anObject's"

	| offsetOf |
	offsetOf := [ :each |
	            (each class includesBehavior: Timespan)
		            ifTrue: [ each start offset ]
		            ifFalse: [
			            (each class includesBehavior: DateAndTime)
				            ifTrue: [ each offset ]
				            ifFalse: [ nil ] ] ].
	^ (offsetOf value: anAnswer)
		  ifNil: [ false ]
		  ifNotNil: [ :offset | offset == (offsetOf value: anObject) ]
]

{ #category : 'running' }
VMPrimitiveOverridesDateTest >> tearDown [

	VMPrimitiveOverrides hidden: false.
	super tearDown
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testAddDays [

	| counts |
	counts := self counts.
	self dates do: [ :date | counts do: [ :count | self assertSameAnswer: [ :each | each addDays: count ] for: date ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testAddMonths [

	| counts |
	counts := self counts , #( 11 23 -13 -25 1199 -1199 24000 ).
	self dates do: [ :date | counts do: [ :count | self assertSameAnswer: [ :each | each addMonths: count ] for: date ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testAddMonthsAtTheEndsOfMonths [
	"The last days of months, to months that are shorter, in leap years and in others"

	#( 2023 2024 1900 2000 2100 1 ) do: [ :year |
		1 to: 12 do: [ :month |
			| date |
			date := Date year: year month: month day: (Month daysInMonth: month forYear: year).
			-14 to: 14 do: [ :count | self assertSameAnswer: [ :each | each addMonths: count ] for: date ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testCalendarOfDateAndTimes [
	"DateAndTime>>#julianDayOffset and #dayMonthYearDo:, through what reads them"

	self dateAndTimes , (self dates collect: [ :each | each start ]) do: [ :dateAndTime |
		#( #julianDayOffset #julianDayNumber #year #month #dayOfMonth #dayOfYear #dayOfWeek #midnight #asDate ) do: [ :selector |
			self assertSameAnswer: [ :each | each perform: selector ] for: dateAndTime ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testDateAndTimePlus [

	| operands |
	operands := self offsets , (self offsets collect: [ :each | each negated ]) , {
		            (Duration days: 1000000).
		            (Duration seconds: 86400 * 3 + 5 nanoSeconds: 999999999).
		            (Duration seconds: -86400 * 3 - 5 nanoSeconds: -999999999).
		            (Duration basicNew seconds: 7 / 2 nanoSeconds: 0).
		            (Duration seconds: (2 raisedTo: 70)).
		            3.
		            nil.
		            (Month year: 2020 month: 2) }.
	self dateAndTimes do: [ :dateAndTime |
		operands do: [ :operand | self assertSameAnswer: [ :each | each + operand ] for: dateAndTime ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testOverridesArePresent [

	| subtraction addDays addMonths |
	subtraction := SystemVersion current major < 14
		               ifTrue: [ 'VM-Plugins-Primitives-Overrides-Pharo12to13' ]
		               ifFalse: [ 'VM-Plugins-Primitives-Overrides-Pharo14' ].
	addDays := subtraction.
	addMonths := SystemVersion current major = 12
		             ifTrue: [ 'VM-Plugins-Primitives-Overrides-Pharo12' ]
		             ifFalse: [ 'VM-Plugins-Primitives-Overrides-Pharo13' ].
	self assert: (Timespan >> #-) package name equals: subtraction.
	self assert: (Date >> #addDays:) package name equals: addDays.
	self assert: (Date >> #addMonths:) package name equals: addMonths.
	SystemVersion current major < 14 ifTrue: [
		self assert: (DateAndTime >> #-) package name equals: subtraction ].
	#( #+ #julianDayOffset #dayMonthYearDo: ) do: [ :selector |
		self assert: (DateAndTime >> selector) package name equals: 'VM-Plugins-Primitives-Overrides' ].
	"the methods that the fast paths compute in place are Pharo's"
	self assert: (Date lookupSelector: #respondsTo:) methodClass equals: Object.
	self assert: (Duration lookupSelector: #respondsTo:) methodClass equals: Object.
	self assert: (Date class lookupSelector: #canUnderstand:) methodClass equals: Behavior.
	self assert: (Date class lookupSelector: #starting:duration:) methodClass equals: Timespan class.
	self assert: (Date lookupSelector: #asDateAndTime) methodClass equals: Timespan
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testRespondsToAsDateAndTime [
	"VMPrimitiveOverrides class>>#respondsToAsDateAndTime: answers what respondsTo: answers, or nil when it leaves the question to respondsTo:"

	self operandsOfSubtraction do: [ :operand |
		| class answer |
		class := operand class.
		answer := VMPrimitiveOverrides respondsToAsDateAndTime: operand.
		(class == Date or: [ class == DateAndTime or: [ class == Duration ] ])
			ifTrue: [ self assert: answer equals: (operand respondsTo: #asDateAndTime) ]
			ifFalse: [ self assert: answer isNil ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testSubtraction [
	"Timespan>>#- and DateAndTime>>#-, for receivers of each kind and operands of every kind"

	| receivers operands |
	receivers := (self dates first: 40) , (self dateAndTimes first: 40) , {
		             (Timespan starting: DateAndTime now duration: 5 hours).
		             (Month year: 2024 month: 2).
		             (Week starting: Date today).
		             (Year year: 2001) }.
	operands := self operandsOfSubtraction.
	receivers do: [ :receiver | operands do: [ :operand | self assertSameAnswer: [ :each | each - operand ] for: receiver ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testSubtractionWithAnExtension [
	"While Magnitude has a method asDateAndTime (as an extension of a user could add), Durations understand it: the subtractions of Durations take the branch of DateAndTimes, with and without the overrides"

	| receivers operands |
	(Magnitude includesSelector: #asDateAndTime) ifTrue: [ ^ self skip: 'Magnitude has a method asDateAndTime' ].
	receivers := (self dates first: 10) , (self dateAndTimes first: 10).
	operands := { 3 days. 1 hours negated. (Duration seconds: 100 nanoSeconds: 999999999). Date today. 3 }.
	self assert: (VMPrimitiveOverrides respondsToAsDateAndTime: 3 days) equals: false.
	Magnitude compile: 'asDateAndTime
	^ DateAndTime year: 2000 month: 1 day: 1 hour: 0 minute: 0 second: 0 offset: Duration zero' classified: '*VM-Plugins-Primitives-Overrides-Tests'.
	[
	self assert: (VMPrimitiveOverrides respondsToAsDateAndTime: 3 days) equals: true.
	self assert: (VMPrimitiveOverrides respondsToAsDateAndTime: 3 days) equals: (3 days respondsTo: #asDateAndTime).
	receivers do: [ :receiver | operands do: [ :operand | self assertSameAnswer: [ :each | each - operand ] for: receiver ] ] ]
		ensure: [ Magnitude removeSelector: #asDateAndTime ].
	self assert: (VMPrimitiveOverrides respondsToAsDateAndTime: 3 days) equals: false
]
