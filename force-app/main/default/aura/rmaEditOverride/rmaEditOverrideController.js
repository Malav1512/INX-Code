({
    doInit: function(component, event, helper) {
        component.set("v.showModal", true);
    },

    handleCancel: function(component, event, helper) {
        component.set("v.showModal", false);
        // Navigate back to the RMA record detail page
        var navEvt = $A.get("e.force:navigateToSObject");
        navEvt.setParams({
            "recordId": component.get("v.recordId"),
            "slideDevName": "detail"
        });
        navEvt.fire();
    }
})