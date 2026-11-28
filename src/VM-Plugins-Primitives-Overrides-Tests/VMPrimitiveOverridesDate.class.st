"
I am a subclass of Date of a user that changes `asDateAndTime` and `dayOfMonth`, which `Date>>#addDays:` and `#addMonths:` send: their overrides take the fast paths only for Dates, not for me, and `VMPrimitiveOverridesDateTest` checks that I get Pharo's answers.
"
Class {
	#name : 'VMPrimitiveOverridesDate',
	#superclass : 'Date',
	#category : 'VM-Plugins-Primitives-Overrides-Tests',
	#package : 'VM-Plugins-Primitives-Overrides-Tests'
}

{ #category : 'converting' }
VMPrimitiveOverridesDate >> asDateAndTime [

	^ start + (Duration days: 1)
]

{ #category : 'accessing' }
VMPrimitiveOverridesDate >> dayOfMonth [

	^ 1
]
