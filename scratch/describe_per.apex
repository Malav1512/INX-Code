Map<String, Schema.SObjectField> fields = Schema.SObjectType.Partner_Enduser_Relationship__c.fields.getMap();
for (String fieldName : fields.keySet()) {
    System.debug(fieldName);
}
