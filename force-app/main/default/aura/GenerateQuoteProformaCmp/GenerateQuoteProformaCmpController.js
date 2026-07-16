({
    doInit: function(component, event, helper) {

        // **********************************************
        // FIX: RESET COMPONENT STATE ON QUICK ACTION RE-OPEN
        // **********************************************
        component.set("v.installments", [{'amount':0,'paid':false}]); // Reset installments
        component.set("v.selectedTaxType", "");                         // Reset Tax Type
        component.set("v.paidAmount", 0);                              // Reset paid amount
        component.set("v.nowPaying", 0);                                // Reset now paying
        component.set("v.remainingAmount", 0);                         // Reset remaining amount
        component.set("v.showIframe", false);                          // Hide the iframe view
        // **********************************************
        var recordId = component.get("v.recordId");
        let today = new Date();
        let yyyy = today.getFullYear();
        let mm = String(today.getMonth() + 1).padStart(2, '0');
        let dd = String(today.getDate()).padStart(2, '0');
        let todayStr = `${yyyy}-${mm}-${dd}`;
        component.set("v.tDate", todayStr);
        var getTotalAction = component.get("c.getTotalQuoteAmount"); 
        getTotalAction.setParams({ recordId: recordId });
        getTotalAction.setCallback(this, function(response) {
            if (response.getState() === "SUCCESS") {
                let totalAmount = response.getReturnValue() || 0;
                component.set("v.totalAmount", totalAmount); 
            } else {
                console.error('Error loading total quote amount', response.getError());
            }
        });
        $A.enqueueAction(getTotalAction);

        if(!component.get("v.installments") || component.get("v.installments").length === 0){
            component.set("v.installments", [{ amount: 0, paid: false }]);
        }
        component.set("v.remainingAmount", 0);
    },

    saveInvoice: function(component, event, helper) {
        const action = component.get("c.savePdf");
        // Collect all required parameters from component
        const params = {
            recordId: component.get("v.recordId"),
            tDate: component.get("v.tDate"),
            dueDate: component.get("v.dueDate"),
            paid: component.get("v.paidAmount"),
            paying: component.get("v.nowPaying"),
            remaining: component.get("v.remainingAmount"),
            taxAmount: component.get("v.taxAmount"),
            totalGrandAmount: component.get("v.totalGrandAmount"),
            selectedTaxType: component.get("v.selectedTaxType"),
            shipVia: component.get("v.shipVia"),
            index: component.get("v.index"),
            paymentTerm: component.get("v.paymentTerm"),
            totalpaidPercentage: component.get("v.totalPaidAmount"),
            totalUnpaidPercentage: component.get("v.totalUnpaidAmount")
        };
        action.setParams(params);
    
        //  Handle callback
        action.setCallback(this, function(response) {
            const state = response.getState();
            if (state === "SUCCESS") {
                const toastEvent = $A.get("e.force:showToast");
                if (toastEvent) {
                    toastEvent.setParams({
                        title: "Success!",
                        message: "The Proforma Invoice PDF has been successfully saved to the record.",
                        type: "success"
                    });
                    toastEvent.fire();
                } else {
                    alert("Success: PDF saved!");
                }
    
                $A.get("e.force:closeQuickAction").fire();
                $A.get("e.force:refreshView").fire();
            } else {
                // Handle Apex errors cleanly
                const errors = response.getError();
                let errorMessage = "Unknown error occurred.";
                if (errors && errors[0]) {
                    if (errors[0].message) {
                        errorMessage = errors[0].message;
                    } else if (errors[0].pageErrors && errors[0].pageErrors[0].message) {
                        errorMessage = errors[0].pageErrors[0].message;
                    }
                }
    
                const toastEvent = $A.get("e.force:showToast");
                if (toastEvent) {
                    toastEvent.setParams({
                        title: "Error Saving PDF",
                        message: errorMessage,
                        type: "error"
                    });
                    toastEvent.fire();
                } else {
                    alert("Error Saving PDF: " + errorMessage);
                }
    
                console.error("Save PDF Error:", errors);
            }
        });
    
        $A.enqueueAction(action);
    },
    

    addInstallment : function(component) {
        try {
            let installments = component.get("v.installments");
            installments.push({ amount: 0, paid: false });
            component.set("v.installments", installments);
           // component.handleCalculatePaid();
        } catch(e) {
            console.error('Error in addInstallment', e);
        }
    },

   updateInstallmentAmountWrapper : function(component, event) {
    try {
        let source = event.getSource();
        let indexString = source ? source.get("v.name") : null;
        let index = (indexString !== null && indexString !== undefined) ? parseInt(indexString, 10) : -1;
        let value = event.getParam("value"); 

        if (index >= 0) {
            let installments = component.get("v.installments");
			installments[index].amount = value ? Number(value) : 0; 
            component.set("v.installments", installments);
            } else {
            console.error('CRITICAL: Index retrieval failed for Amount. Raw index:', indexString);
        }
    } catch(e) {
        console.error('Exception in updateInstallmentAmountWrapper', e);
    }
},
    
   // From GenerateQuoteProformaCmpController.js (with the fix)
updateInstallmentPaidWrapper: function(component, event) {
    try {
        let source = event.getSource();
        let indexString = source ? source.get("v.name") : null;
        let index = (indexString !== null && indexString !== undefined) ? parseInt(indexString, 10) : -1;
        
        // FIX: Use event.getParam('checked') for lightning:input type="checkbox"
        let checked = event.getParam("checked"); 
		if (index >= 0) {
            let installments = component.get("v.installments");
            installments[index].paid = checked;
            component.set("v.installments", installments); 
           } else {
            console.error('CRITICAL: Index retrieval failed for Paid. Raw index:', indexString);
        }
    } catch(e) {
        console.error('Exception in updateInstallmentPaidWrapper', e);
    }
},


    handleCalculatePaid : function(component) {
        try {
            let installments = component.get("v.installments");
            let totalAmount = Number(component.get("v.totalAmount") || 0); 
            let totalPaid = 0;
			if(totalAmount <= 0) {
                component.set("v.paidPercentage", 0);
                component.set("v.remainingAmount", 0);
                return;
            }
            totalPaid = installments.reduce((sum, inst) => {
                if (inst.paid) {
                    return sum + Number(inst.amount || 0);
                }
                return sum;
            }, 0);
            
            let percent = (totalPaid / totalAmount) * 100;
            let remainingAmount = totalAmount - totalPaid;
            component.set("v.paidPercentage", percent.toFixed(2));
            component.set("v.remainingAmount", remainingAmount.toFixed(2));
        } catch(e) {
            console.error('Error in handleCalculatePaid', e);
        }
    },

handleTaxTypeChange: function (cmp, event) {
        // This will contain the string of the "value" attribute of the selected option
        var selectedOptionValue = event.getParam("value");
        cmp.set("v.selectedTaxType", selectedOptionValue);
        var taxRate = 0;
        if(selectedOptionValue == 'IGST') {
            taxRate = 0.18; // 18%
        } else if(selectedOptionValue == 'SGST/CGST'){
             taxRate = 0.18;
        }else if(selectedOptionValue == 'ONHST'){
             taxRate = 0.13;
        }
        cmp.set("v.taxRate", taxRate);
        
       
    },

handleNext: function(component, event, helper) {

    // ========== STEP 1: Get Fields ==========
    let dateInput = component.find("dateInput");
    let dueDateInput = component.find("dueDateInput");
    let installments = component.get("v.installments");

    let isValid = true;

    // ========== STEP 2: Clear previous validation messages ==========
    dateInput.setCustomValidity("");
    dueDateInput.setCustomValidity("");

    // ========== STEP 3: Validate Date Fields ==========
    let dateValue = dateInput.get("v.value");
    let dueDateValue = dueDateInput.get("v.value");

    if (!dateValue) {
        dateInput.setCustomValidity("Please select a date.");
        isValid = false;
    }

    if (!dueDateValue) {
        dueDateInput.setCustomValidity("Please select a due date.");
        isValid = false;
    }

    // Show validation messages
    dateInput.reportValidity();
    dueDateInput.reportValidity();

    // ========== STEP 4: Validate Amount Fields ==========
    let amountInputs = component.find("amountInput");
    let totalPercentage = 0;

    if (Array.isArray(amountInputs)) {

        amountInputs.forEach((input, idx) => {
            let value = Number(input.get("v.value") || 0);

            // Individual field validation
            if (value <= 0) {
               input.setCustomValidity("Please enter a valid amount greater than 0.");
                isValid = false;
            } else {
                input.setCustomValidity("");
            }
            input.reportValidity();

            // Keep running total
            totalPercentage += value;
        });

    } else if (amountInputs) {
        // Single input case
        let value = Number(amountInputs.get("v.value") || 0);

        if (value <= 0) {
             amountInputs.setCustomValidity("Please enter a valid amount greater than 0.");
            isValid = false;
        } else {
            amountInputs.setCustomValidity("");
        }
        amountInputs.reportValidity();

        totalPercentage = value;

    } else {
        console.warn(" No amount inputs found!");
    }

    // NEW TOTAL VALIDATION
    if (totalPercentage > 100) {
       isValid = false;
        // Optionally show a toast message
        let toast = $A.get("e.force:showToast");
        if (toast) {
            toast.setParams({
                title: "Validation Error",
                message: `Total Installment Percentage cannot exceed 100%. Currently: ${totalPercentage}%`,
                type: "error"
            });
            toast.fire();
        }
    }

    // ========== STEP 5: Stop if Validation Fails ==========
    if (!isValid) {
        helper.showToast("Error", "Please correct the highlighted errors before proceeding.", "error");
        return;
    }


    // ========== STEP 6: Calculation ==========
        let totalQuoteAmount = Number(component.get("v.totalAmount") || 0);
        let taxAmount = totalQuoteAmount * component.get("v.taxRate");
        component.set("v.taxAmount", taxAmount.toFixed(2));
        let totalGrandAmount = taxAmount + totalQuoteAmount;
        component.set("v.totalGrandAmount", totalGrandAmount.toFixed(2));
    	let totalPaidAmount = 0;
        let totalUnpaidAmount = 0;
    	installments.forEach((inst, index) => {
            // Ensure the amount is a number (default to 0 if invalid/empty)
            let amount = Number(inst.amount || 0); 
            
            if (inst.paid) {
                totalPaidAmount += amount; // Accumulate paid installment amounts
            } else {
                totalUnpaidAmount += amount; // Accumulate unpaid installment amounts
                component.set("v.index", index+1);
            }
            component.set('v.totalPaidAmount', totalPaidAmount);
            component.set('v.totalUnpaidAmount', totalUnpaidAmount);
        });
	let paidPercentage = (totalPaidAmount * totalGrandAmount) / 100;
    let nowPaying = (totalUnpaidAmount * totalGrandAmount) / 100;
    let quoteAmountRemaining = totalGrandAmount - (paidPercentage + nowPaying);
    component.set("v.paidAmount", paidPercentage.toFixed(2));
    component.set("v.remainingAmount", quoteAmountRemaining.toFixed(2));
    component.set("v.nowPaying", nowPaying.toFixed(2));
    component.set("v.showIframe", true);

	var paymentTermVal = component.get("v.paymentTerm") || "";
    var encodedPaymentTerm = encodeURIComponent(paymentTermVal);
    component.set("v.encodedPaymentTerm", encodedPaymentTerm);

    var shipViaVal = component.get("v.shipVia") || "";
    var encodedshipVia = encodeURIComponent(shipViaVal);
    component.set("v.encodedshipVia", encodedshipVia);
},

// Example using Array.prototype.map() to create a new array of simple values
getSimplifiedInstallmentData: function(component) {
    let installments = component.get("v.installments");
    
    // Map transforms the array into a new, simplified array
    let simpleData = installments.map((inst, index) => {
        return {
            installment: index + 1,
            amount: Number(inst.amount) || 0, // Ensure amount is treated as a number
            isPaid: inst.paid // Boolean value
        };
    });
    
    return simpleData;
},
    handleClose: function (component) {
        $A.get("e.force:closeQuickAction").fire();
    }
})