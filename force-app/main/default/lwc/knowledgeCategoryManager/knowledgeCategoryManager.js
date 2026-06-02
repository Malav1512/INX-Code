import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import saveCategory from '@salesforce/apex/CMSCategoryController.saveCategory';
import deleteCategory from '@salesforce/apex/CMSCategoryController.deleteCategory';
import reorderCategories from '@salesforce/apex/CMSCategoryController.reorderCategories';

export default class KnowledgeCategoryManager extends LightningElement {
    @api moduleId;
    @api categories = [];

    @track isModalOpen = false;
    @track isSaving = false;
    @track modalData = {};
    @track isEditMode = false;
    @track dragStartIndex = null;

    get hasCategories() {
        return this.filteredCategories.length > 0;
    }

    get filteredCategories() {
        if (!this.moduleId) return [];
        return this.categories.filter(cat => cat.Module__c === this.moduleId);
    }

    get orderedCategories() {
        return [...this.filteredCategories]
            .sort((a, b) => (a.Sequence__c || 0) - (b.Sequence__c || 0))
            .map(cat => {
                const parentCat = this.categories.find(c => c.Id === cat.Parent_Category__c);
                return {
                    ...cat,
                    parentName: parentCat ? parentCat.Name : '',
                    rowClass: cat.Active__c ? 'category-row active-row' : 'category-row inactive-row'
                };
            });
    }

    get parentCategoryOptions() {
        const options = [{ label: '-- None --', value: '' }];
        this.filteredCategories.forEach(cat => {
            // Prevent circular dependency: if editing, exclude current category
            if (this.isEditMode && cat.Id === this.modalData.Id) return;
            options.push({ label: cat.Name, value: cat.Id });
        });
        return options;
    }

    get modalTitle() {
        return this.isEditMode ? 'Edit Category' : 'Create Category';
    }

    // Drag and Drop
    handleDragStart(event) {
        this.dragStartIndex = event.currentTarget.dataset.index;
        event.currentTarget.classList.add('dragging');
        event.dataTransfer.effectAllowed = 'move';
        event.dataTransfer.setData('text/plain', event.currentTarget.dataset.id);
    }

    handleDragEnd(event) {
        event.currentTarget.classList.remove('dragging');
    }

    handleDragOver(event) {
        event.preventDefault();
        event.dataTransfer.dropEffect = 'move';
    }

    handleDrop(event) {
        event.preventDefault();
        const draggedId = event.dataTransfer.getData('text/plain');
        const dropCard = event.target.closest('.category-row');
        if (!dropCard) return;

        const dropIndex = dropCard.dataset.index;
        if (this.dragStartIndex === null || this.dragStartIndex === dropIndex) return;

        let list = [...this.orderedCategories];
        const draggedItem = list.splice(this.dragStartIndex, 1)[0];
        list.splice(dropIndex, 0, draggedItem);

        const orderedIds = list.map(item => item.Id);

        reorderCategories({ orderedIds })
            .then(() => {
                this.showToast('Success', 'Category order updated', 'success');
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to update order: ' + error.body.message, 'error');
            });
    }

    handleActiveToggle(event) {
        const catId = event.target.dataset.id;
        const isActive = event.target.checked;
        const originalCategory = this.categories.find(c => c.Id === catId);

        if (originalCategory) {
            const updatedCategory = { ...originalCategory, Active__c: isActive };
            saveCategory({ category: updatedCategory })
                .then(() => {
                    this.showToast('Success', `${updatedCategory.Name} active status updated`, 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to update status: ' + error.body.message, 'error');
                    event.target.checked = !isActive;
                });
        }
    }

    // Modal
    handleNewCategory() {
        this.isEditMode = false;
        this.modalData = {
            Name: '',
            Parent_Category__c: '',
            Category_Type__c: 'general',
            Description__c: '',
            Module__c: this.moduleId,
            Active__c: true,
            Sequence__c: this.filteredCategories.length + 1
        };
        this.isModalOpen = true;
    }

    handleEditCategory(event) {
        this.isEditMode = true;
        const catId = event.target.dataset.id;
        const originalCategory = this.categories.find(c => c.Id === catId);
        if (originalCategory) {
            this.modalData = { ...originalCategory };
            this.isModalOpen = true;
        }
    }

    handleDeleteCategory(event) {
        const catId = event.target.dataset.id;
        const originalCategory = this.categories.find(c => c.Id === catId);

        if (confirm(`Are you sure you want to delete category "${originalCategory.Name}"? This will delete the category definition.`)) {
            deleteCategory({ categoryId: catId })
                .then(() => {
                    this.showToast('Success', 'Category deleted successfully', 'success');
                    this.dispatchEvent(new CustomEvent('refresh'));
                })
                .catch(error => {
                    this.showToast('Error', 'Failed to delete category: ' + error.body.message, 'error');
                });
        }
    }

    handleInputChange(event) {
        const field = event.target.dataset.field;
        this.modalData = { ...this.modalData, [field]: event.target.value };
    }

    closeModal() {
        this.isModalOpen = false;
    }

    handleSave() {
        const allValid = [
            ...this.template.querySelectorAll('lightning-input'),
            ...this.template.querySelectorAll('lightning-textarea'),
            ...this.template.querySelectorAll('lightning-combobox')
        ].reduce((validSoFar, inputCmp) => {
            inputCmp.reportValidity();
            return validSoFar && inputCmp.checkValidity();
        }, true);

        if (!allValid) {
            this.showToast('Warning', 'Please fill in all required fields.', 'warning');
            return;
        }

        this.isSaving = true;
        saveCategory({ category: this.modalData })
            .then(() => {
                this.showToast('Success', 'Category saved successfully', 'success');
                this.isModalOpen = false;
                this.isSaving = false;
                this.dispatchEvent(new CustomEvent('refresh'));
            })
            .catch(error => {
                this.showToast('Error', 'Failed to save category: ' + error.body.message, 'error');
                this.isSaving = false;
            });
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}
