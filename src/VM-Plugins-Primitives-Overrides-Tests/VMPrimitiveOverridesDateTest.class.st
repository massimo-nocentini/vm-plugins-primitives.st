"
I check the overrides of the arithmetic of dates (`Timespan>>#-`, `DateAndTime>>#-` in Pharo 12 and 13, `Date>>#addDays:`, `Date>>#addMonths:`, `DateAndTime>>#+` and `#dayMonthYearDo:`): each answers what Pharo's code answers, which the same override runs with `VMPrimitiveOverrides hidden: true`. They need no plugin, so nothing is skipped.

The answers are compared by `fingerprintOf:`: the class, and for Timespans, DateAndTimes and Durations every variable, recursively, and whether the offset of the answer is the very object of the receiver's; errors by their classes. The inputs are random days of the years 1 to 3000 and days around the ends of the range of the fast paths (the year 1, the julian day 1e9) and outside it (before the year 1, at the julian days of the year -4713, beyond 1e9), at offsets of whole hours, of seconds, of more than a day, with nanoseconds; starts that are not midnights; counts of days and months small, large, beyond the range, LargeIntegers, Fractions, Floats and nil; and every kind of operand of `-`: Dates, DateAndTimes, Durations, Timespans, Months, Weeks, Years, Schedules, numbers of every class of Pharo, nil, strings, proxies (`VMPrimitiveOverridesDateProxy`), a class of a user that understands `asDateAndTime` (`VMPrimitiveOverridesTimestamp`), a subclass of Date (`VMPrimitiveOverridesDate`), a subclass of DateAndTime (`VMPrimitiveOverridesDateAndTime`), a subclass of Duration (`VMPrimitiveOverridesDuration`), Times, wide strings and symbols, and Durations and numbers when an extension method `asDateAndTime` is added to Magnitude; and of `DateAndTime>>#+`: Durations, a subclass of Duration, numbers, Dates, Months, nil, proxies, and an object whose `asDuration` is a proxy.

Since the answers are the same either way, `testFastPathsRun` checks that the helpers of the fast paths do answer for the days of the years 1 to 3000 and, for `addMonths:`, for every day and Integer count (a comparison of Pharo's code with itself would pass too), `testHelpersOutOfTheRange` that they leave the other days and counts to Pharo's code, `testSwitch` that the global variable `VMPrimitiveDateOverridesActive`, which the overrides of dates read, follows `VMPrimitiveOverrides hidden:` and becomes nil when `VMPrimitiveDateOverrides` is removed, `testDatesWithoutTheirSupport` that the dates then work without the methods of `VMPrimitiveDateOverrides`'s package (as while it is loaded again), `testResumedErrors` that an error resumed by a handler is signalled as many times as by Pharo's code, and `testDatesStandAlone` that the packages of dates need no method of the other packages but `VMPrimitiveOverrides class>>#hidden`, so that loading an older version of those leaves the dates working.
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
	"DateAndTimes of random times of the days of julianDays, with or without nanoseconds, and odd ones: seconds and offsets that are Fractions or Floats, a LargeInteger day, one of a subclass"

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
		add: (DateAndTime year: 2024 month: 2 day: 29 hour: 23 minute: 59 second: 59 offset: -3 hours);
		add: (VMPrimitiveOverridesDateAndTime basicNew setJdn: 2460000 seconds: 86000 nano: 5 offset: 2 hours; yourself).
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
		  (Schedule starting: dateAndTime duration: 2 days).
		  3.
		  0.
		  (2 raisedTo: 70).
		  (2 raisedTo: 70) negated.
		  1 / 2.
		  2.5.
		  1.0e300.
		  2.5s2.
		  nil.
		  'abc'.
		  #asDateAndTime.
		  'abc' asWideString.
		  (String with: (Character value: 300)) asSymbol.
		  (Time fromSeconds: 3600).
		  Object new.
		  (VMPrimitiveOverridesDateProxy on: date).
		  (VMPrimitiveOverridesDateProxy on: dateAndTime).
		  (VMPrimitiveOverridesDateProxy on: 2 hours).
		  (VMPrimitiveOverridesDuration seconds: 3607 nanoSeconds: 11).
		  (VMPrimitiveOverridesTimestamp on: dateAndTime).
		  (VMPrimitiveOverridesDate starting: dateAndTime).
		  (VMPrimitiveOverridesDateAndTime basicNew setJdn: 2460000 seconds: 100 nano: 0 offset: 1 hours; yourself) } , self operandsOfAnonymousSubclasses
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
	counts := self counts , #( 11 23 -13 -25 1199 -1199 24000 40000000 40000001 -40000000 -40000001 32000000 -24000 ) , { SmallInteger maxVal. SmallInteger minVal. SmallInteger maxVal + 1. SmallInteger minVal - 1. 12 * (2 raisedTo: 70) }.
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
	"DateAndTime>>#dayMonthYearDo:, through what reads it, and what reads the julian day number"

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
		            -7.
		            (2 raisedTo: 70).
		            1 / 2.
		            2.5.
		            nil.
		            (Date year: 2021 month: 3 day: 7).
		            (Month year: 2020 month: 2).
		            (Timespan starting: DateAndTime now duration: 5 hours).
		            (VMPrimitiveOverridesDateProxy on: 2 hours).
		            (VMPrimitiveOverridesDateProxy on: (Date year: 2021 month: 3 day: 7)).
		            (VMPrimitiveOverridesDuration seconds: 86400 * 2 + 7 nanoSeconds: 999).
		            (VMPrimitiveOverridesDuration seconds: -3600 nanoSeconds: -5).
		            (VMPrimitiveOverridesTimestamp on: (DateAndTime year: 2022 month: 11 day: 30 hour: 13 minute: 14 second: 15 offset: 2 hours)) }.
	self dateAndTimes do: [ :dateAndTime |
		operands do: [ :operand | self assertSameAnswer: [ :each | each + operand ] for: dateAndTime ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testOverridesArePresent [

	| subtraction addDays addMonths |
	subtraction := SystemVersion current major < 14
		               ifTrue: [ 'VM-Plugins-Primitives-Overrides-Dates-Pharo12to13' ]
		               ifFalse: [ 'VM-Plugins-Primitives-Overrides-Dates-Pharo14' ].
	addDays := subtraction.
	addMonths := SystemVersion current major = 12
		             ifTrue: [ 'VM-Plugins-Primitives-Overrides-Dates-Pharo12' ]
		             ifFalse: [ 'VM-Plugins-Primitives-Overrides-Dates-Pharo13' ].
	self
		assert: (Timespan >> #-) package name = subtraction
		description: 'Timespan>>#- is not in ', subtraction, ': an image that had an older version of BaselineOfVMPluginsPrimitives loads the new one only after a get (see the README)'.
	self assert: (Date >> #addDays:) package name equals: addDays.
	self assert: (Date >> #addMonths:) package name equals: addMonths.
	SystemVersion current major < 14 ifTrue: [
		self assert: (DateAndTime >> #-) package name equals: subtraction ].
	#( #+ #dayMonthYearDo: ) do: [ :selector |
		self assert: (DateAndTime >> selector) package name equals: 'VM-Plugins-Primitives-Overrides-Dates' ].
	"the methods that the fast paths compute in place are Pharo's"
	"the messages of Pharo's respondsTo:, which the shortcut answers for the classes of Pharo: they look up the selector, nothing else. Behavior>>#canUnderstand: may be the override of the package VM-Plugins-Primitives-Overrides, which answers what Pharo's code answers (VMPrimitiveOverridesLookupTest) and then runs that code"
	{
		(Object >> #respondsTo:) -> #( #class #canUnderstand: ).
		(Behavior >> #canUnderstand:) -> ((Behavior >> #canUnderstand:) package name = 'VM-Plugins-Primitives-Overrides'
			 ifTrue: [ #( #classAndMethodFor:do:ifAbsent: #lookupChecksFor: #primCanUnderstand:in:checks: #class #== #lookupAnswer:for:checks: ) ]
			 ifFalse: [ #( #classAndMethodFor:do:ifAbsent: ) ]).
		(Behavior >> #classAndMethodFor:do:ifAbsent:) -> #( #withAllSuperclassesDo: #compiledMethodAt:ifPresent: #value:value: #value ).
		(Behavior >> #withAllSuperclassesDo:) -> #( #value: #superclass #== #withAllSuperclassesDo: ).
		(Behavior >> #compiledMethodAt:ifPresent:) -> #( #methodDict #at:ifPresent: ).
		(Behavior >> #superclass) -> #().
		"its lazy initialization sends new to MethodDictionary"
		(Behavior >> #methodDict) -> #( #== #new ) } do: [ :each |
		self assert: (each value includesAll: each key messages) description: each key printString , ' sends other messages' ].
	self classesOfTheShortcut do: [ :class |
		self assert: (class lookupSelector: #respondsTo:) methodClass equals: Object.
		#( #canUnderstand: #classAndMethodFor:do:ifAbsent: #withAllSuperclassesDo: #compiledMethodAt:ifPresent: #superclass #methodDict ) do: [ :selector |
			self assert: (class class lookupSelector: selector) methodClass equals: Behavior ] ].
	{ Date. Month. Week. Year. Schedule. Timespan } do: [ :class |
		self assert: (class lookupSelector: #asDateAndTime) methodClass equals: Timespan ].
	self assert: (DateAndTime lookupSelector: #asDateAndTime) methodClass equals: DateAndTime.
	self assert: (Date class lookupSelector: #starting:duration:) methodClass equals: Timespan class.
	self assert: (Duration lookupSelector: #asDuration) methodClass equals: Duration
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testRespondsToAsDateAndTime [
	"VMPrimitiveDateOverrides class>>#respondsToAsDateAndTime: (a Date and a DateAndTime, then what the class of the operand answers to Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime) answers what the operand answers to respondsTo: #asDateAndTime for the classes of the shortcut, and nil for every other class, their subclasses among them, which leave the question to respondsTo:"

	| shortcut implementors |
	shortcut := self classesOfTheShortcut.
	self operandsOfSubtraction do: [ :operand |
		| class answer |
		class := operand class.
		answer := VMPrimitiveDateOverrides respondsToAsDateAndTime: operand.
		((class == Date or: [ class == DateAndTime ]) or: [ answer isNil ]) ifFalse: [
			self assert: answer equals: class vmPrimitiveInstancesRespondToAsDateAndTime ].
		(shortcut includes: class)
			ifTrue: [ self assert: answer equals: (operand respondsTo: #asDateAndTime) ]
			ifFalse: [ self assert: answer isNil ] ].
	"every class of the shortcut is among the operands"
	self assert: (shortcut allSatisfy: [ :class | self operandsOfSubtraction anySatisfy: [ :operand | operand class == class ] ]).
	{ Object. Magnitude. Number. Integer. Float. LargeInteger. String. Symbol. Character. UndefinedObject. Object class. Date class. Date. DateAndTime. VMPrimitiveOverridesDateProxy. VMPrimitiveOverridesTimestamp } do: [ :class |
		self assert: class vmPrimitiveInstancesRespondToAsDateAndTime isNil ].
	{ Behavior. Date class. DateAndTime class } do: [ :class | self assert: (class >> #vmPrimitiveInstancesRespondToAsDateAndTime) isQuick ].
	"the methods of the shortcut are those of the metaclasses of its classes, String's for its four, and Behavior's, the default"
	implementors := (#vmPrimitiveInstancesRespondToAsDateAndTime implementors collect: [ :each | each methodClass ]) asSet.
	self
		assert: implementors
		equals: ((shortcut reject: [ :class | class includesBehavior: String ]) collect: [ :class | class class ]) asSet , { String class. Behavior } asSet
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
	"While Magnitude has a method asDateAndTime (as an extension of a user could add), Durations and numbers understand it: their subtractions take the branch of DateAndTimes, with and without the overrides. The method is put in Magnitude's dictionary and taken out without a notification, so that nothing is logged and no package is changed; other processes see it while the test runs"

	| receivers operands method workingCopy modified |
	(Magnitude includesSelector: #asDateAndTime) ifTrue: [ ^ self skip: 'Magnitude has a method asDateAndTime' ].
	workingCopy := self workingCopyOfTheTests.
	modified := workingCopy ifNotNil: [ :each | each modified ].
	receivers := (self dates first: 10) , (self dateAndTimes first: 10).
	operands := { 3 days. 1 hours negated. (Duration seconds: 100 nanoSeconds: 999999999). Date today. 3. 2 raisedTo: 70. (2 raisedTo: 70) negated. 1 / 2. 2.5. 1.0e300. 2.5s2 }.
	operands do: [ :each | self assert: (VMPrimitiveDateOverrides respondsToAsDateAndTime: each) equals: ((each isKindOf: Date) or: [ each isKindOf: DateAndTime ]) ].
	method := Magnitude compiler
		          source: 'asDateAndTime
	^ DateAndTime year: 2000 month: 1 day: 1 hour: 0 minute: 0 second: 0 offset: Duration zero';
		          compile.
	Magnitude methodDict at: #asDateAndTime put: method.
	[
	operands do: [ :each |
		self assert: (VMPrimitiveDateOverrides respondsToAsDateAndTime: each) equals: true.
		self assert: (each respondsTo: #asDateAndTime) ].
	receivers do: [ :receiver | operands do: [ :operand | self assertSameAnswer: [ :each | each - operand ] for: receiver ] ] ]
		ensure: [ Magnitude methodDict removeKey: #asDateAndTime ifAbsent: [ nil ] ].
	operands do: [ :each | self assert: (VMPrimitiveDateOverrides respondsToAsDateAndTime: each) equals: ((each isKindOf: Date) or: [ each isKindOf: DateAndTime ]) ].
	self deny: (Magnitude includesSelector: #asDateAndTime).
	workingCopy ifNotNil: [ :each | self assert: each modified equals: modified ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testFastPathsRun [
	"The fast paths answer, rather than leave the work to Pharo's code, for the days of the years 1 to 3000 and the counts of every day, and, for addMonths:, every day and Integer count: a test that the comparisons do not only compare Pharo's code with itself"

	| offsets |
	offsets := self offsets first: 7.
	(self julianDays first: 200) do: [ :jdn |
		| date |
		date := Date starting: (DateAndTime basicNew setJdn: jdn seconds: 43200 nano: 0 offset: (offsets atRandom: random); yourself).
		#( 0 1 31 365 1000 ) do: [ :count |
			self assert: (date start midnightAfterDaysOrNil: count) notNil.
			self assert: (date start midnightAfterMonthsOrNil: count translatedTo: date start offset) notNil.
			self assert: (date start midnightAfterMonthsOrNil: count) notNil ] ].
	{ Date year: -500 month: 3 day: 1. Date year: 3000000 month: 3 day: 1. Date year: 2020 month: 6 day: 15 } do: [ :date |
		{ 1. -1. 40000001. -40000001. SmallInteger maxVal. 2 raisedTo: 70. (2 raisedTo: 70) negated } do: [ :count |
			self assert: (date start midnightAfterMonthsOrNil: count translatedTo: date start offset) notNil.
			self assert: (date start midnightAfterMonthsOrNil: count) notNil ] ].
	{ Date today. DateAndTime now. 3 days. Month current. Week current. Year current. Timespan current. Time now. 3. 2 raisedTo: 70. (2 raisedTo: 70) negated. 1 / 2. 2.5. 1.0e300. 2.5s2. 'abc'. #abc. 'abc' asWideString. (String with: (Character value: 300)) asSymbol } do: [ :operand |
		self assert: (VMPrimitiveDateOverrides respondsToAsDateAndTime: operand) notNil ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testHelpersOutOfTheRange [
	"The helpers leave to Pharo's code the days out of the range (addDays:), the counts that are not Integers or that are too large (addDays:), the offsets that are not Durations or whose seconds are not SmallIntegers, and the operands of the subtraction of other classes (subclasses are tested by testRespondsToAsDateAndTimeOfSubclasses)"

	| inRange noSeconds |
	inRange := Date year: 2020 month: 6 day: 15.
	{ Date year: -500 month: 3 day: 1. Date year: 3000000 month: 3 day: 1 } do: [ :date |
		self assert: (date start midnightAfterDaysOrNil: 1) isNil ].
	{ 2 raisedTo: 70. 1 / 2. 1.5. nil } do: [ :count |
		self assert: (inRange start midnightAfterDaysOrNil: count) isNil ].
	{ 1 / 2. 1.5. nil. 2.5s2. '1' } do: [ :count |
		self assert: (inRange start midnightAfterMonthsOrNil: count) isNil.
		self assert: (inRange start midnightAfterMonthsOrNil: count translatedTo: inRange start offset) isNil ].
	self assert: (inRange start midnightAfterDaysOrNil: 1000000000) isNil.
	self assert: (inRange start midnightAfterMonthsOrNil: 1 translatedTo: 3600) isNil.
	self assert: (inRange start midnightAfterMonthsOrNil: 1 translatedTo: nil) isNil.
	{ Duration basicNew. Duration basicNew seconds: 7 / 2 nanoSeconds: 0. Duration basicNew seconds: 3600.5 nanoSeconds: 0 } do: [ :offset |
		noSeconds := self rawDateAndTime: { 2451545. 0. 0. offset }.
		self assert: (noSeconds midnightAfterDaysOrNil: 1) isNil.
		self assert: (noSeconds julianDayAfterMonthsOrNil: 1) isNil.
		self assert: (noSeconds midnightAfterMonthsOrNil: 1) isNil.
		self assert: (noSeconds midnightAfterMonthsOrNil: 1 translatedTo: 1 hours) isNil ].
	{ nil. 'abc' asText. Object new. VMPrimitiveOverridesDateProxy on: inRange. VMPrimitiveOverridesTimestamp on: inRange start } do: [ :operand |
		self assert: (VMPrimitiveDateOverrides respondsToAsDateAndTime: operand) isNil ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testSwitch [
	"The overrides of dates read the global variable VMPrimitiveDateOverridesActive, without a message (VMPrimitiveDateOverrides class>>#active answers it): it follows VMPrimitiveOverrides class>>#hidden:, VMPrimitiveDateOverrides class>>#initialize sets it, and #unload, sent when the class is removed, makes it nil"

	VMPrimitiveOverrides hidden: true.
	self assert: VMPrimitiveOverrides hidden.
	self assert: VMPrimitiveDateOverrides active equals: false.
	self assert: (Smalltalk globals at: #VMPrimitiveDateOverridesActive) equals: false.
	VMPrimitiveOverrides hidden: false.
	self deny: VMPrimitiveOverrides hidden.
	self assert: VMPrimitiveDateOverrides active equals: true.
	self assert: (Smalltalk globals at: #VMPrimitiveDateOverridesActive) equals: true.
	"as after a removal, then a load, and while hidden"
	[
	VMPrimitiveDateOverrides unload.
	self assert: VMPrimitiveDateOverrides active isNil.
	self assert: (Smalltalk globals includesKey: #VMPrimitiveDateOverridesActive).
	VMPrimitiveDateOverrides initialize.
	self assert: VMPrimitiveDateOverrides active equals: true.
	VMPrimitiveOverrides hidden: true.
	VMPrimitiveDateOverrides unload.
	VMPrimitiveDateOverrides initialize.
	self assert: VMPrimitiveDateOverrides active equals: false ] ensure: [ VMPrimitiveOverrides hidden: false ].
	self assert: VMPrimitiveDateOverrides active equals: true.
	"each override reads the variable, and sends no message to read the switch"
	self overridesOfDates do: [ :method |
		self assert: (method literals identityIncludes: (Smalltalk globals associationAt: #VMPrimitiveDateOverridesActive)).
		self deny: (method messages includes: #active).
		self deny: (method literals anySatisfy: [ :each | each isVariableBinding and: [ each key = #VMPrimitiveDateOverrides ] ]) ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testDatesStandAlone [
	"The overrides of dates and the methods they send are in the packages of dates, which no older version of BaselineOfVMPluginsPrimitives names, and need nothing of the other packages of the repository but VMPrimitiveOverrides class>>#hidden: loading an older version of those (which removes what it does not have) leaves the dates working"

	| datePackages otherPackages |
	datePackages := self packagesOfDates.
	self assert: datePackages size >= 4.
	otherPackages := PackageOrganizer default packages select: [ :package |
		                 (package name beginsWith: 'VM-Plugins-Primitives') and: [ (datePackages includes: package) not ] ].
	{ Timespan >> #-. Date >> #addDays:. Date >> #addMonths:. DateAndTime >> #+. DateAndTime >> #dayMonthYearDo: } do: [ :method |
		self assert: (datePackages includes: method package) ].
	datePackages do: [ :package |
		package methods do: [ :method |
			"the messages sent: none is implemented only by the other packages of the repository"
			method messages do: [ :selector |
				| implementors |
				implementors := selector implementors.
				(implementors notEmpty and: [ implementors allSatisfy: [ :each | otherPackages includes: each package ] ]) ifTrue: [
					self
						assert: (selector == #hidden and: [ method methodClass == VMPrimitiveDateOverrides class ])
						description: method printString , ' sends ' , selector printString , ', which only the other packages implement' ] ].
			"the classes referred to: none is of the other packages but VMPrimitiveOverrides, for #hidden"
			method literals do: [ :literal |
				(literal isVariableBinding and: [ literal value isClass and: [ otherPackages includes: literal value package ] ]) ifTrue: [
					self
						assert: (literal value == VMPrimitiveOverrides and: [ method selector == #initialize ])
						description: method printString , ' refers to ' , literal value name ] ] ] ]
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testAddMonthsOutOfTheRange [
	"Days before the year 1 and after the julian day 1e9, where the julian days of Pharo are not inverses and the fast path computes each conversion of Pharo's code, with counts of every size"

	| dates counts |
	dates := OrderedCollection new.
	(((1 to: 150) collect: [ :i | (random nextInteger: 1800000) - 80000 ]) ,
	 ((1 to: 60) collect: [ :i | 1000000000 + (random nextInteger: 1000000000000) ]) ,
	 #( -32046 -32045 -32044 -32043 -1 0 1 1721057 1721058 1721059 1721425 1721426 1000000000 1000000001 ) ,
	 { SmallInteger maxVal // 4. SmallInteger maxVal - 86400. SmallInteger minVal // 4 }) do: [ :jdn |
		dates add: (Date starting: (DateAndTime basicNew
					  setJdn: jdn
					  seconds: (random nextInteger: 86400) - 1
					  nano: 0
					  offset: (self offsets atRandom: random);
					  yourself)) ].
	counts := #( 0 1 -1 2 11 12 13 -12 -13 1199 -24000 40000001 -40000001 ) , { SmallInteger maxVal. SmallInteger minVal. 2 raisedTo: 70. (2 raisedTo: 70) negated }.
	dates do: [ :date | counts do: [ :count | self assertSameAnswer: [ :each | each addMonths: count ] for: date ] ]
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> classesOfTheShortcut [
	"The classes for which Behavior>>#vmPrimitiveInstancesRespondToAsDateAndTime answers, and VMPrimitiveDateOverrides class>>#respondsToAsDateAndTime: for their instances"

	^ { Date. DateAndTime. Month. Week. Year. Schedule. Timespan. Duration. Time. SmallInteger. LargePositiveInteger. LargeNegativeInteger. SmallFloat64. BoxedFloat64. Fraction. ScaledDecimal. ByteString. WideString. ByteSymbol. WideSymbol }
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> packagesOfDates [
	"The packages of the overrides of dates loaded in the image"

	^ PackageOrganizer default packages select: [ :package | package name beginsWith: 'VM-Plugins-Primitives-Overrides-Dates' ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesDateTest >> workingCopyOfTheTests [
	"The working copy of Monticello of my package, or nil"

	^ (Smalltalk globals at: #MCWorkingCopy ifAbsent: [ nil ]) ifNotNil: [ :class |
		  ((class respondsTo: #allWorkingCopies)
			   ifTrue: [ class allWorkingCopies ]
			   ifFalse: [ class allManagers ])
			  detect: [ :each | each packageName = 'VM-Plugins-Primitives-Overrides-Tests' ]
			  ifNone: [ nil ] ]
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> overridesOfDates [
	"The overrides of dates of this image"

	^ { Timespan >> #-. Date >> #addDays:. Date >> #addMonths:. DateAndTime >> #+. DateAndTime >> #dayMonthYearDo: } ,
	  (SystemVersion current major < 14
		   ifTrue: [ { DateAndTime >> #- } ]
		   ifFalse: [ #() ])
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testDatesWithoutTheirSupport [
	"While the switch is nil, as after VM-Plugins-Primitives-Overrides-Dates-Support is removed (VMPrimitiveDateOverrides class>>#unload), the overrides of dates run Pharo's code and send none of the methods of that package: with these methods out of their classes, as when the package is loaded again and its class exists before its methods, the dates work, and answer what Pharo's code answers"

	| support methods date dateAndTime blocks expected actual |
	support := PackageOrganizer default packageNamed: 'VM-Plugins-Primitives-Overrides-Dates-Support'.
	date := Date year: 2021 month: 3 day: 7.
	dateAndTime := DateAndTime year: 2022 month: 11 day: 30 hour: 13 minute: 14 second: 15 offset: 2 hours.
	blocks := {
		          [ date addDays: 3 ].
		          [ date addMonths: 5 ].
		          [ date - (Date year: 2020 month: 1 day: 1) ].
		          [ date - 3 days ].
		          [ date - dateAndTime ].
		          [ dateAndTime - date ].
		          [ dateAndTime - 7 ].
		          [ dateAndTime + 3 days ].
		          [ dateAndTime + date ].
		          [ dateAndTime month ].
		          [ date monthIndex ].
		          [ date printString ].
		          [ (Month year: 2020 month: 2) - (Week starting: date) ] }.
	expected := self pharo: [ blocks collect: [ :each | self outcomeOf: [ :x | each value ] for: nil ] ].
	methods := support methods asArray.
	self assert: methods size >= 20.
	[
	Smalltalk globals at: #VMPrimitiveDateOverridesActive put: nil.
	methods do: [ :each | each methodClass methodDict removeKey: each selector ].
	self deny: (DateAndTime includesSelector: #midnightAfterDaysOrNil:).
	self deny: (Behavior includesSelector: #vmPrimitiveInstancesRespondToAsDateAndTime).
	actual := blocks collect: [ :each | self outcomeOf: [ :x | each value ] for: nil ].
	Date today.
	DateAndTime now year ] ensure: [
		methods do: [ :each | each methodClass methodDict at: each selector put: each ].
		VMPrimitiveDateOverrides initialize ].
	self assert: actual equals: expected.
	self assert: VMPrimitiveDateOverrides active equals: true.
	self assert: (Behavior includesSelector: #vmPrimitiveInstancesRespondToAsDateAndTime)
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testResumedErrors [
	"A Date whose start has an offset without seconds (a Duration of nil seconds): each read of its day signals MessageNotUnderstood, which a handler resumes with a value that changes from one signal to the next. The overrides signal as many times as Pharo's code, and answer what it answers"

	| run |
	run := [ :block |
	       | count answer |
	       count := 0.
	       answer := [ [ block value ] on: MessageNotUnderstood do: [ :error | count := count + 1. error resume: count * 86400 * 31 ] ]
		                 on: Error
		                 do: [ :error | error class ].
	       { count. (self fingerprintOf: answer) } ].
	{ Duration basicNew. (Duration basicNew instVarNamed: #nanos put: 0; yourself) } do: [ :offset |
		| date |
		date := Date basicNew start: (self rawDateAndTime: { 2451545. 0. 0. offset }); duration: (Duration days: 1); yourself.
		{ [ date addMonths: 1 ]. [ date addMonths: 13 ]. [ date addMonths: -25 ]. [ date addDays: 1 ]. [ date start + 1 hours ]. [ date start - 1 hours ]. [ date - (Date year: 2000 month: 1 day: 1) ]. [ date start month ]. [ date start year ]. [ date monthIndex ]. [ date dayOfMonth ] } do: [ :block |
			self assert: (run value: block) equals: (self pharo: [ run value: block ]) ] ]
]

{ #category : 'helpers' }
VMPrimitiveOverridesDateTest >> anonymousSubclassOf: aClass instanceSide: instanceSources classSide: classSources [
	"A subclass of aClass that is not in the system, with these methods, compiled and put in its dictionaries without notifications"

	| class |
	class := aClass newAnonymousSubclass.
	instanceSources do: [ :source |
		| method |
		method := class compiler source: source; compile.
		class addSelectorSilently: method selector withMethod: method ].
	classSources do: [ :source |
		| method |
		method := class class compiler source: source; compile.
		class class addSelectorSilently: method selector withMethod: method ].
	^ class
]

{ #category : 'data' }
VMPrimitiveOverridesDateTest >> operandsOfAnonymousSubclasses [
	"Instances of subclasses of DateAndTime, Date and Duration: without methods, with a method respondsTo: or canUnderstand: that answers false, with a method on the class side, two levels deep"

	| dateAndTime plain middle |
	dateAndTime := [ :class | class basicNew setJdn: 2460000 seconds: 100 nano: 0 offset: 1 hours; yourself ].
	plain := self anonymousSubclassOf: DateAndTime instanceSide: #() classSide: #().
	middle := self anonymousSubclassOf: Date instanceSide: #( 'respondsTo: aSymbol
	^ false' ) classSide: #().
	^ {
		  (dateAndTime value: plain).
		  (dateAndTime value: (self anonymousSubclassOf: plain instanceSide: #() classSide: #())).
		  (dateAndTime value: (self anonymousSubclassOf: DateAndTime instanceSide: #( 'respondsTo: aSymbol
	^ false' ) classSide: #())).
		  (dateAndTime value: (self anonymousSubclassOf: DateAndTime instanceSide: #() classSide: #( 'canUnderstand: aSymbol
	^ false' ))).
		  (dateAndTime value: (self anonymousSubclassOf: DateAndTime instanceSide: #() classSide: #( 'new
	^ super new' ))).
		  (dateAndTime value: (self anonymousSubclassOf: DateAndTime instanceSide: #() classSide: #( 'compiledMethodAt: aSymbol ifPresent: aBlock
	^ nil' ))).
		  ((self anonymousSubclassOf: Date instanceSide: #( 'asDateAndTime
	^ start + 1 hours' ) classSide: #()) basicNew start: (dateAndTime value: DateAndTime); duration: (Duration days: 1); yourself).
		  ((self anonymousSubclassOf: middle instanceSide: #() classSide: #()) basicNew start: (dateAndTime value: DateAndTime); duration: (Duration days: 1); yourself).
		  ((self anonymousSubclassOf: Duration instanceSide: #() classSide: #()) basicNew seconds: 3600 nanoSeconds: 5).
		  ((self anonymousSubclassOf: Duration instanceSide: #( 'asDateAndTime
	^ DateAndTime year: 2000 month: 1 day: 1' ) classSide: #()) basicNew seconds: 3600 nanoSeconds: 5) }
]

{ #category : 'tests' }
VMPrimitiveOverridesDateTest >> testRespondsToAsDateAndTimeOfSubclasses [
	"A subclass of a class of the shortcut answers nil, whatever it defines: its instances are asked respondsTo:, which a subclass may change"

	| headers |
	headers := #( 'respondsTo: aSymbol' 'asDateAndTime' ).
	self classesOfTheShortcut do: [ :class |
		| subclass |
		subclass := [ class newAnonymousSubclass ] on: Error do: [ nil ].
		subclass ifNotNil: [
			self assert: subclass vmPrimitiveInstancesRespondToAsDateAndTime isNil.
			self assert: (self anonymousSubclassOf: subclass instanceSide: #() classSide: #()) vmPrimitiveInstancesRespondToAsDateAndTime isNil ] ].
	{ DateAndTime. Date. Duration. Month. Time } do: [ :class |
		headers do: [ :header |
			self assert: (self anonymousSubclassOf: class instanceSide: { header , '
	^ nil' } classSide: #()) vmPrimitiveInstancesRespondToAsDateAndTime isNil ].
		self assert: (self anonymousSubclassOf: class instanceSide: #() classSide: #( 'canUnderstand: aSymbol
	^ false' )) vmPrimitiveInstancesRespondToAsDateAndTime isNil ].
	{ VMPrimitiveOverridesDate. VMPrimitiveOverridesDateAndTime. VMPrimitiveOverridesDuration } do: [ :class |
		self assert: class vmPrimitiveInstancesRespondToAsDateAndTime isNil ]
]
