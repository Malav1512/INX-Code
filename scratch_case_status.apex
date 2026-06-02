Schema.DescribeFieldResult statusResult = Case.Status.getDescribe();
List<Schema.PicklistEntry> statusPle = statusResult.getPicklistValues();
System.debug('--- CASE STATUS VALUES ---');
for(Schema.PicklistEntry f : statusPle) {
    System.debug('STATUS_VALUE: ' + f.getValue() + ' (' + f.getLabel() + ')');
}
